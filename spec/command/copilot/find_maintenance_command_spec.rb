require 'rails_helper'

RSpec.describe Copilot::FindMaintenanceCommand do
  let!(:tenant) { create(:tenant) }
  let!(:contact) { create(:copilot_contact, :driver, tenant:, default_plate: 'RHJ4E07') }

  context 'with pending and finished orders' do
    let!(:administrative) { create(:copilot_contact, tenant:) }

    before do
      create(:maintenance_order, tenant:, number: 1, plate: 'RHJ4E07', status_type: 'finished', opened_at: 60.days.ago, finished_at: 58.days.ago,
                                 odometer_km: 440_000, next_preventive_km: 450_000)
      create(:maintenance_order, tenant:, number: 2, plate: 'RHJ4E07', status_type: 'finished', opened_at: 20.days.ago, finished_at: 18.days.ago,
                                 odometer_km: 452_000)
      create(:maintenance_order, tenant:, number: 3, plate: 'RHJ4E07', status_type: 'waiting_parts', opened_at: 2.days.ago, odometer_km: 453_000,
                                 estimated_completion_at: 1.day.ago, reported_defect: 'Freio puxando', driver_name: 'OUTRO MOTORISTA', total_cents: 99_900)
      create(:maintenance_order, tenant:, number: 4, plate: 'RHJ4E07', status_type: 'cancelled', next_preventive_km: 999_000)
      create(:maintenance_order, tenant:, number: 5, plate: 'EEE5E55')
      create(:maintenance_order, number: 6, plate: 'RHJ4E07')
    end

    it 'shows the pending orders and the last finished one of the plate' do
      vehicle = described_class.call(contact)[:vehicles].sole

      expect(vehicle[:plate]).to eq('RHJ4E07')
      expect(vehicle[:pending_orders].sole).to include(
        number: 3, status: MaintenanceOrder.human_enum_name(:status_type, :waiting_parts), overdue: true, reported_defect: 'Freio puxando',
      )
      expect(vehicle[:last_finished_order]).to include(number: 2, overdue: false)
    end

    it 'tells how far the next preventive is, even when it is overdue' do
      expect(described_class.call(contact)[:vehicles].sole[:next_preventive])
        .to eq(due_km: 450_000, current_km: 453_000, remaining_km: -3_000, odometer_read_on: 2.days.ago.to_date)
    end

    it 'never reveals costs or the driver of the order' do
      expect(described_class.call(contact).to_json).not_to match(/cents|OUTRO MOTORISTA|driver/)
    end

    it 'does not find the plate of another driver' do
      expect(described_class.call(contact, plate: 'EEE5E55')).to eq(status: :not_found, last_synced_at: nil)
    end

    it 'shows an administrative contact the requested plate' do
      expect(described_class.call(administrative, plate: 'EEE-5E55')[:vehicles].sole[:pending_orders].pluck(:number)).to eq([5])
      expect(described_class.call(administrative)).to eq(status: :missing_filter, last_synced_at: nil)
    end
  end

  it 'answers without orders, preventive or odometer' do
    expect(described_class.call(contact)).to eq(
      status: :ok, last_synced_at: nil, vehicles: [{ plate: 'RHJ4E07', pending_orders: [], last_finished_order: nil, next_preventive: nil }],
    )
  end

  context 'with a preventive and an unknown odometer' do
    before { create(:maintenance_order, tenant:, plate: 'RHJ4E07', status_type: 'finished', odometer_km: nil, next_preventive_km: 450_000) }

    it 'keeps the next preventive' do
      expect(described_class.call(contact)[:vehicles].sole[:next_preventive])
        .to eq(due_km: 450_000, current_km: nil, remaining_km: nil, odometer_read_on: nil)
    end
  end

  context 'with imports of the reports the odometer comes from' do
    before do
      create(:atua_import, tenant:, report_type: 'manifests', status_type: 'succeeded', finished_at: Time.zone.local(2026, 12, 21, 14))
      create(:atua_import, tenant:, report_type: 'fleet_vehicles', status_type: 'succeeded', finished_at: Time.zone.local(2026, 12, 20, 5))
    end

    it 'tells the oldest synchronization of the two reports' do
      expect(described_class.call(contact)[:last_synced_at]).to eq(Time.zone.local(2026, 12, 20, 5))
    end
  end
end
