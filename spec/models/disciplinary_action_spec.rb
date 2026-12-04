require 'rails_helper'

RSpec.describe DisciplinaryAction do
  describe 'validations' do
    it 'requires a known kind, the date and the reason' do
      disciplinary_action = described_class.new(kind_type: 'unknown')

      expect(disciplinary_action).not_to be_valid
      expect(disciplinary_action.errors.attribute_names).to include(:kind_type, :occurred_on, :reason)
    end

    it 'accepts a suspension of up to 30 days' do
      expect(build(:disciplinary_action, :suspension, suspension_days: 30)).to be_valid
      expect(build(:disciplinary_action, :suspension, suspension_days: 31)).not_to be_valid
      expect(build(:disciplinary_action, :suspension, suspension_days: 0)).not_to be_valid
    end
  end

  describe '#suspension_end_on' do
    it 'counts the first day of the suspension' do
      disciplinary_action = build(:disciplinary_action, :suspension, suspension_days: 3, suspension_start_on: Date.new(2026, 11, 30))

      expect(disciplinary_action.suspension_end_on).to eq(Date.new(2026, 12, 2))
    end

    it 'is blank for a warning' do
      expect(build(:disciplinary_action, kind_type: 'written_warning').suspension_end_on).to be_nil
    end
  end

  describe '#suspension_dates' do
    it 'lists every day of the suspension' do
      disciplinary_action = build(:disciplinary_action, :suspension, suspension_days: 3, suspension_start_on: Date.new(2026, 11, 30))

      expect(disciplinary_action.suspension_dates.to_a).to eq([Date.new(2026, 11, 30), Date.new(2026, 12, 1), Date.new(2026, 12, 2)])
    end

    it 'is empty for a warning' do
      expect(build(:disciplinary_action, kind_type: 'written_warning').suspension_dates).to eq([])
    end
  end

  describe 'scopes' do
    let(:tenant) { create(:tenant) }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', company_type: 'transjr') }
    let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', company_type: 'mme') }
    let!(:jose_warning) { create(:disciplinary_action, employee: jose, occurred_on: Date.new(2026, 10, 5)) }
    let!(:ana_suspension) { create(:disciplinary_action, :suspension, employee: ana, occurred_on: Date.new(2026, 11, 10)) }

    it 'filters by the name and the company of the employee' do
      expect(described_class.by_name('jose')).to contain_exactly(jose_warning)
      expect(described_class.by_company_type('mme')).to contain_exactly(ana_suspension)
    end

    it 'filters by the kind' do
      expect(described_class.by_kind_type('suspension')).to contain_exactly(ana_suspension)
    end

    it 'filters by the period of the occurrence' do
      expect(described_class.by_period_start(Date.new(2026, 11, 10))).to contain_exactly(ana_suspension)
      expect(described_class.by_period_end(Date.new(2026, 11, 9))).to contain_exactly(jose_warning)
    end

    it 'filters the suspensions that reach the period' do
      week = Date.new(2026, 11, 13)..Date.new(2026, 11, 19)
      create(:disciplinary_action, :suspension, employee: jose, suspension_start_on: Date.new(2026, 11, 20))

      expect(described_class.suspensions_overlapping(week)).to contain_exactly(ana_suspension)
      expect(described_class.suspensions_overlapping(Date.new(2026, 12, 15)..Date.new(2026, 12, 21))).to be_empty
    end

    it 'counts the records of each kind' do
      expect(described_class.counts_by_kind).to eq(verbal_warning: 1, written_warning: 0, suspension: 1)
    end
  end
end
