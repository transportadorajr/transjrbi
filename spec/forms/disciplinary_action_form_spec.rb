require 'rails_helper'

RSpec.describe DisciplinaryActionForm do
  let(:tenant) { create(:tenant) }
  let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA') }

  describe '#save' do
    it 'creates the warning of the employee' do
      form = described_class.new(tenant:, employee_id: jose.id, kind_type: 'written_warning', occurred_on: Date.new(2026, 11, 20),
                                 reason: '  Uso do celular ao volante ', notes: '', suspension_days: 2, suspension_start_on: Date.new(2026, 11, 21))

      expect { expect(form.save).to be(true) }.to change(DisciplinaryAction, :count).by(1)

      expect(DisciplinaryAction.last).to have_attributes(tenant:, employee: jose, kind_type: 'written_warning', occurred_on: Date.new(2026, 11, 20),
                                                         reason: 'Uso do celular ao volante', notes: nil, suspension_days: nil,
                                                         suspension_start_on: nil)
    end

    it 'creates the suspension of the employee' do
      form = described_class.new(tenant:, employee_id: jose.id, kind_type: 'suspension', occurred_on: Date.new(2026, 11, 20),
                                 reason: 'Reincidência', suspension_days: 3, suspension_start_on: Date.new(2026, 11, 23))

      expect { expect(form.save).to be(true) }.to change(DisciplinaryAction, :count).by(1)

      expect(DisciplinaryAction.last).to have_attributes(kind_type: 'suspension', suspension_days: 3, suspension_start_on: Date.new(2026, 11, 23))
    end

    it 'requires the employee, the kind, the date and the reason' do
      form = described_class.new(tenant:)

      expect { expect(form.save).to be_falsey }.not_to change(DisciplinaryAction, :count)
      expect(form.errors.full_messages).to eq(
        ['Funcionário não pode ficar em branco', 'Tipo não pode ficar em branco', 'Data da ocorrência não pode ficar em branco',
         'Motivo não pode ficar em branco'],
      )
    end

    it 'requires the days and the start of a suspension' do
      form = described_class.new(tenant:, employee_id: jose.id, kind_type: 'suspension', occurred_on: Date.new(2026, 11, 20), reason: 'Reincidência')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Dias de suspensão não pode ficar em branco', 'Início da suspensão não pode ficar em branco'])
    end

    it 'rejects a suspension longer than 30 days' do
      form = described_class.new(tenant:, employee_id: jose.id, kind_type: 'suspension', occurred_on: Date.new(2026, 11, 20), reason: 'Reincidência',
                                 suspension_days: 31, suspension_start_on: Date.new(2026, 11, 23))

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Dias de suspensão deve ser menor ou igual a 30'])
    end

    context 'when the employee belongs to another tenant' do
      let!(:stranger) { create(:employee, name: 'FUNCIONÁRIO DE OUTRA') }

      it 'ignores the employee' do
        form = described_class.new(tenant:, employee_id: stranger.id, kind_type: 'verbal_warning', occurred_on: Date.new(2026, 11, 20),
                                   reason: 'Atraso')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['Funcionário não pode ficar em branco'])
      end
    end

    context 'when the employee already has a suspension' do
      let!(:existing) { create(:disciplinary_action, :suspension, employee: jose) }

      it 'clears the suspension when it becomes a warning' do
        form = described_class.for_disciplinary_action(existing)
        form.assign_attributes(kind_type: 'written_warning')

        expect(form.save).to be(true)
        expect(existing.reload).to have_attributes(kind_type: 'written_warning', suspension_days: nil, suspension_start_on: nil)
      end
    end
  end
end
