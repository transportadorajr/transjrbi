require 'rails_helper'

RSpec.describe Atua::SaveComponentChangesCommand do
  let(:tenant) { create(:tenant) }

  before do
    create(:atua_vehicle, tenant:, plate: 'TBR2J02')
    create(:atua_vehicle, tenant:, plate: 'RHJ4E07')
  end

  def create_expense(history_code: 512, plate: 'TBR2J02', on: Date.new(2026, 12, 15), description: 'PLACA:TBR2J02-KM: 283275 ATRASO', **attributes)
    create(:atua_expense, tenant:, plate:, history_code:, posted_on: on, document_on: on, description:, total_cents: 485_717, **attributes)
  end

  context 'when an oil change expense has the odometer on the invoice' do
    let!(:expense) { create_expense(raw_data: [{ 'ds_complemento_favorecido' => 'KM 585' }]) }

    it 'creates the oil change with the odometer of the invoice' do
      result = nil

      expect { result = described_class.call(tenant) }.to change(VehicleComponentChange, :count).by(1)

      expect(result).to have_attributes(created: 1, updated: 0, removed: 0, skipped: 0)
      expect(VehicleComponentChange.last).to have_attributes(tenant:, plate: 'TBR2J02', component_type: 'oil', changed_on: Date.new(2026, 12, 15),
                                                             odometer_km: 283_275, interval_km: 40_000, odometer_review_at: nil,
                                                             atua_expense: expense, created_by: nil)
    end

    it 'does not duplicate the change when it runs again' do
      described_class.call(tenant)

      expect { described_class.call(tenant) }.not_to change(VehicleComponentChange, :count)
      expect(described_class.call(tenant)).to have_attributes(created: 0, skipped: 1)
    end

    it 'repeats the interval of the last change of the plate' do
      create(:vehicle_component_change, tenant:, plate: 'TBR2J02', changed_on: Date.new(2026, 6, 1), odometer_km: 220_000, interval_km: 60_000)

      described_class.call(tenant)

      expect(expense.reload.vehicle_component_change).to have_attributes(odometer_km: 283_275, interval_km: 60_000)
    end
  end

  context 'when the invoice odometer is lower than the last odometer of the tractor' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'TBR2J02', changed_on: Date.new(2026, 11, 1), odometer_km: 290_000)
      create_expense(description: 'PLACA:TBR2J02-KM: 28327 ATRASO')
    end

    it 'keeps the last odometer and marks the change to be reviewed' do
      described_class.call(tenant)

      change = VehicleComponentChange.find_by(changed_on: Date.new(2026, 12, 15))
      expect(change).to have_attributes(odometer_km: 290_000, odometer_review?: true)
    end
  end

  context 'when a later reading is higher than the invoice odometer' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'TBR2J02', changed_on: Date.new(2026, 12, 16), odometer_km: 300_000)
      create_expense
    end

    it 'accepts the invoice odometer, since only earlier readings are compared' do
      described_class.call(tenant)

      expect(VehicleComponentChange.find_by(changed_on: Date.new(2026, 12, 15))).to have_attributes(odometer_km: 283_275, odometer_review?: false)
    end
  end

  context 'when the invoice has no odometer' do
    it 'estimates the odometer from the last reading and marks it to be reviewed' do
      create(:maintenance_order, tenant:, number: 1, plate: 'TBR2J02', opened_at: Time.zone.local(2026, 12, 1, 8), odometer_km: 281_000)
      create_expense(description: '- CODIGO NOTA:624533 - PLACA:TBR2J02')

      described_class.call(tenant)

      expect(VehicleComponentChange.last).to have_attributes(odometer_km: 281_000, odometer_review?: true)
    end

    it 'skips the expense when there is no reading to estimate from' do
      create_expense(description: '- CODIGO NOTA:624533 - PLACA:TBR2J02')

      expect { described_class.call(tenant) }.not_to change(VehicleComponentChange, :count)
    end
  end

  context 'when a battery expense is imported' do
    before do
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 10), odometer_km: 462_000)
      create_expense(history_code: 330, plate: 'RHJ4E07', description: 'PLACA RHJ4E07 BATERIA ONU 2794')
    end

    it 'creates a battery change with the estimated odometer and no interval' do
      described_class.call(tenant)

      expect(VehicleComponentChange.find_by(component_type: :battery)).to have_attributes(odometer_km: 462_000, interval_km: 0, odometer_review?: true)
    end
  end

  context 'when the expense is not of a tractor of the own fleet' do
    before do
      create(:atua_vehicle, tenant:, plate: 'XYZ1A23', ownership: 'Terceiro')
      create_expense(plate: 'XYZ1A23')
      create_expense(plate: 'ABC1D23')
      create_expense(history_code: 434)
    end

    it 'does not create a change' do
      expect { described_class.call(tenant) }.not_to change(VehicleComponentChange, :count)
    end
  end

  context 'when the change was already registered by hand' do
    let!(:manual) do
      create(:vehicle_component_change, tenant:, plate: 'TBR2J02', changed_on: Date.new(2026, 12, 15), odometer_km: 283_300, interval_km: 50_000)
    end
    let!(:expense) { create_expense }

    it 'links the expense to it without changing what was registered' do
      expect { described_class.call(tenant) }.not_to change(VehicleComponentChange, :count)

      expect(manual.reload).to have_attributes(odometer_km: 283_300, interval_km: 50_000, atua_expense: expense)
    end
  end

  context 'when a change to be reviewed was corrected by hand' do
    let!(:expense) { create_expense(description: '- CODIGO NOTA:624533') }

    before do
      create(:vehicle_component_change, tenant:, plate: 'TBR2J02', changed_on: Date.new(2026, 12, 1), odometer_km: 281_000)
      described_class.call(tenant)
      expense.vehicle_component_change.update!(odometer_km: 283_500, odometer_review: false)
    end

    it 'keeps the corrected odometer' do
      described_class.call(tenant)

      expect(expense.reload.vehicle_component_change).to have_attributes(odometer_km: 283_500, odometer_review?: false)
    end
  end

  context 'when the expense is removed from the Atua' do
    let!(:expense) { create_expense }

    before { described_class.call(tenant) }

    it 'removes the change it created' do
      expense.update!(removed_from_atua_at: Time.current)

      expect { described_class.call(tenant) }.to change(VehicleComponentChange, :count).by(-1)
    end

    it 'keeps a change registered by a user and only unlinks the expense' do
      change = expense.vehicle_component_change
      change.update!(created_by: create(:user, tenant:))
      expense.update!(removed_from_atua_at: Time.current)

      expect { described_class.call(tenant) }.not_to change(VehicleComponentChange, :count)
      expect(change.reload.atua_expense).to be_nil
    end
  end

  context 'when another tenant has an oil change expense' do
    before do
      other = create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra')
      create(:atua_vehicle, tenant: other, plate: 'TBR2J02')
      create(:atua_expense, tenant: other, plate: 'TBR2J02', history_code: 512, posted_on: Date.new(2026, 12, 15), description: 'KM: 283275')
    end

    it 'does not create a change for this tenant' do
      expect { described_class.call(tenant) }.not_to change(tenant.vehicle_component_changes, :count)
    end
  end
end
