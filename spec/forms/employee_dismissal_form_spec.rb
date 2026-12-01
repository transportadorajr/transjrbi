require 'rails_helper'

RSpec.describe EmployeeDismissalForm do
  let!(:employee) { create(:employee, admitted_on: Date.new(2024, 3, 10)) }

  describe '.for_employee' do
    around { |example| travel_to(Time.zone.local(2026, 12, 1, 10)) { example.run } }

    it 'suggests today as the dismissal date of an employee not dismissed yet' do
      form = described_class.for_employee(employee)

      expect(form).to have_attributes(dismissed_on: Date.new(2026, 12, 1), severance_paid_on: nil,
                                      severance_due_on: Date.new(2026, 12, 11))
    end

    context 'when the employee is already dismissed' do
      before { employee.update!(dismissed_on: Date.new(2026, 11, 20), severance_paid_on: Date.new(2026, 11, 28)) }

      it 'keeps the dates of the dismissal' do
        expect(described_class.for_employee(employee)).to have_attributes(dismissed_on: Date.new(2026, 11, 20),
                                                                          severance_paid_on: Date.new(2026, 11, 28))
      end
    end
  end

  describe '#save' do
    it 'registers the dismissal and deactivates the employee' do
      form = described_class.new(employee:, dismissed_on: '2026-11-20', severance_paid_on: '')

      expect { expect(form.save).to be(true) }.not_to change(Employee, :count)

      expect(employee.reload).to have_attributes(dismissed_on: Date.new(2026, 11, 20), severance_paid_on: nil)
      expect(employee).not_to be_activated
    end

    context 'when the employee is already dismissed' do
      before { employee.update!(dismissed_on: Date.new(2026, 11, 20), activated: false) }

      it 'registers the severance payment' do
        form = described_class.new(employee:, dismissed_on: '2026-11-20', severance_paid_on: '2026-11-28')

        expect { expect(form.save).to be(true) }.not_to change(Employee, :count)
        expect(employee.reload).to have_attributes(dismissed_on: Date.new(2026, 11, 20), severance_paid_on: Date.new(2026, 11, 28))
      end
    end

    it 'requires the dismissal date' do
      form = described_class.new(employee:, dismissed_on: '', severance_paid_on: '')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Data de saída não pode ficar em branco'])
      expect(employee.reload).to have_attributes(dismissed_on: nil)
      expect(employee).to be_activated
    end

    it 'rejects a dismissal before the admission and a payment before the dismissal' do
      form = described_class.new(employee:, dismissed_on: '2024-03-09', severance_paid_on: '2024-03-08')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly(
        'Data de saída não pode ser anterior à data de admissão',
        'Data do pagamento da rescisão não pode ser anterior à data de saída',
      )
      expect(employee.reload.dismissed_on).to be_nil
    end
  end
end
