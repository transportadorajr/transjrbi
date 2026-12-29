require 'rails_helper'

RSpec.describe WorkScheduleDay do
  let(:employee) { create(:employee) }

  describe 'validations' do
    it 'requires the reason of a leave' do
      day = build(:work_schedule_day, employee:, kind_type: 'leave')

      expect(day).not_to be_valid
      expect(day.errors.full_messages).to eq(['Motivo do afastamento não pode ficar em branco'])
    end

    it 'rejects a leave reason on a day off' do
      day = build(:work_schedule_day, employee:, leave_reason_type: 'medical_appointment')

      expect(day).not_to be_valid
      expect(day.errors.full_messages).to eq(['Motivo do afastamento deve ficar em branco'])
    end

    it 'rejects an unknown kind' do
      day = build(:work_schedule_day, employee:, kind_type: 'vacation')

      expect(day).not_to be_valid
      expect(day.errors.full_messages).to eq(['Tipo não está incluído na lista'])
    end

    it 'rejects a certificate on another kind of entry or of another tenant' do
      day_off = build(:work_schedule_day, employee:, medical_certificate: create(:medical_certificate, employee:))
      stranger = build(:work_schedule_day, :leave, employee:, medical_certificate: create(:medical_certificate))

      expect([day_off, stranger].map(&:valid?)).to eq([false, false])
      expect(day_off.errors).to be_of_kind(:medical_certificate, :present)
      expect(stranger.errors).to be_of_kind(:medical_certificate, :other_tenant)
    end

    it 'accepts a leave with its reason' do
      expect(build(:work_schedule_day, :leave, employee:)).to be_valid
    end

    context 'when the employee already has an entry on the date' do
      before { create(:work_schedule_day, employee:, date: Date.new(2026, 11, 24)) }

      it 'rejects a second entry on the same date' do
        day = build(:work_schedule_day, :leave, employee:, date: Date.new(2026, 11, 24))

        expect(day).not_to be_valid
        expect(day.errors.full_messages).to eq(['Data já está em uso'])
      end
    end
  end

  describe '.on_sundays' do
    let!(:sunday) { create(:work_schedule_day, employee:, date: Date.new(2026, 11, 22)) }

    before { create(:work_schedule_day, employee:, date: Date.new(2026, 11, 23)) }

    it 'keeps only the entries on Sundays' do
      expect(described_class.on_sundays).to eq([sunday])
    end
  end

  describe '.by_period' do
    let!(:inside) { create(:work_schedule_day, employee:, date: Date.new(2026, 11, 22)) }
    let!(:outside) { create(:work_schedule_day, employee:, date: Date.new(2026, 11, 29)) }

    it 'keeps only the entries of the dates' do
      expect(described_class.by_period(Date.new(2026, 11, 22)..Date.new(2026, 11, 28))).to eq([inside])
    end
  end
end
