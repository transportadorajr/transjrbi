require 'rails_helper'

RSpec.describe Employees::BackfillLegalIdsCommand do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }

  describe '.call' do
    context 'when the employees of the payroll report are registered without a CPF' do
      before { Employees::SeedCommand.call(tenant) }

      it 'fills the CPF of every employee on the payroll CPF report' do
        described_class.call(tenant)

        expect(tenant.employees.where.not(legal_id: nil).count).to eq(84)
        expect(tenant.employees.where(legal_id: nil).order(:company_type, :registration).pluck(:company_type, :registration))
          .to eq([%w[mme 00241], %w[mme 00244], %w[mm_espinola 00101]])
        expect(tenant.employees.find_by!(company_type: 'transjr', registration: '00073').legal_id).to eq('04627125917')
        expect(tenant.employees.find_by!(company_type: 'mme', registration: '00010').legal_id).to eq('02426004924')
        expect(tenant.employees.find_by!(company_type: 'mm_espinola', registration: '00010').legal_id).to eq('02848771909')
        expect(tenant.employees.find_by!(company_type: 'mme', registration: '00166').legal_id).to eq('04721755996')
        expect(other_tenant.employees.count).to eq(0)
      end

      it 'can run again without changing the filled CPFs' do
        described_class.call(tenant)

        expect { described_class.call(tenant) }.not_to(change { tenant.employees.order(:id).pluck(:legal_id, :updated_at) })
      end
    end

    context 'when the employee name was completed from the CT-e' do
      let!(:employee) do
        create(:employee, tenant:, company_type: 'mme', name: 'ALESSANDRO CELESTINO DOS SANTOS', legal_id: nil)
      end

      it 'matches the name truncated by the payroll report' do
        described_class.call(tenant)

        expect(employee.reload.legal_id).to eq('04721755996')
      end
    end

    context 'when the name is written with accents' do
      let!(:employee) { create(:employee, tenant:, company_type: 'mme', name: 'JOÃO RIBEIRO HAMBRUSCH', legal_id: nil) }

      it 'matches the name without accents of the report' do
        described_class.call(tenant)

        expect(employee.reload.legal_id).to eq('72877898920')
      end
    end

    context 'when the name only starts like a name on the report that is not truncated' do
      let!(:employee) { create(:employee, tenant:, company_type: 'mme', name: 'SIDNEY ZENATTI', legal_id: nil) }

      it 'keeps the employee without a CPF' do
        described_class.call(tenant)

        expect(employee.reload.legal_id).to be_nil
      end
    end

    context 'when the employee belongs to another company' do
      let!(:employee) { create(:employee, tenant:, company_type: 'transjr', name: 'SIDNEY ZEN', legal_id: nil) }

      it 'keeps the employee without a CPF' do
        described_class.call(tenant)

        expect(employee.reload.legal_id).to be_nil
      end
    end

    context 'when two employees of the company match the truncated name' do
      let!(:employees) do
        [
          create(:employee, tenant:, company_type: 'mme', name: 'ALESSANDRO CELESTINO DOS SANTOS', legal_id: nil),
          create(:employee, tenant:, company_type: 'mme', name: 'ALESSANDRO CELESTINO DOS SANTOS JUNIOR', legal_id: nil),
        ]
      end

      it 'keeps both employees without a CPF' do
        described_class.call(tenant)

        expect(employees.map { |employee| employee.reload.legal_id }).to eq([nil, nil])
      end
    end

    context 'when the employee already has a CPF' do
      let!(:employee) { create(:employee, tenant:, company_type: 'mme', name: 'SIDNEY ZEN', legal_id: '52998224725') }

      it 'keeps the registered CPF' do
        described_class.call(tenant)

        expect(employee.reload.legal_id).to eq('52998224725')
      end
    end

    context 'when the CPF already belongs to another employee' do
      let!(:holder) { create(:employee, tenant:, company_type: 'transjr', name: 'SIDNEY Z', legal_id: '00594797950') }
      let!(:employee) { create(:employee, tenant:, company_type: 'mme', name: 'SIDNEY ZEN', legal_id: nil) }

      it 'keeps the employee without a CPF instead of failing' do
        described_class.call(tenant)

        expect(employee.reload.legal_id).to be_nil
        expect(holder.reload.legal_id).to eq('00594797950')
      end
    end
  end
end
