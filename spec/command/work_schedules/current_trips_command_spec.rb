require 'rails_helper'

RSpec.describe WorkSchedules::CurrentTripsCommand do
  let(:tenant) { create(:tenant) }
  let(:date) { Date.new(2026, 11, 25) }

  around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

  def create_trip(driver_code, tenant: self.tenant, transport_document: {}, **attributes)
    manifest = create(:atua_manifest, tenant:, **attributes)
    document = create(:atua_transport_document, tenant:, driver_code:, **transport_document)
    create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number)
    manifest
  end

  context 'when the drivers have trips around the date' do
    let!(:open_trip) { create_trip(501, number: '5001', trip_started_at: Time.zone.local(2026, 11, 20, 8), closed_at: nil) }
    let!(:closing_today) do
      create_trip(502, number: '5002', trip_started_at: Time.zone.local(2026, 11, 22, 8), closed_at: Time.zone.local(2026, 11, 25, 7))
    end

    before do
      create_trip(503, trip_started_at: Time.zone.local(2026, 11, 10, 8), closed_at: Time.zone.local(2026, 11, 24, 18))
      create_trip(504, trip_started_at: nil, departure_on: Date.new(2026, 11, 27), closed_at: nil)
      create_trip(505, status: 'Cancelado', trip_started_at: Time.zone.local(2026, 11, 24, 8), closed_at: nil)
      create_trip(506, transport_document: { canceled_at: Time.zone.local(2026, 11, 24, 9) }, trip_started_at: Time.zone.local(2026, 11, 24, 8),
                       closed_at: nil)
      create_trip(501, tenant: create(:tenant), trip_started_at: Time.zone.local(2026, 11, 25, 8), closed_at: nil)
    end

    it 'returns the manifest of the trip each driver is on' do
      expect(described_class.call(tenant, [501, 502, 503, 504, 505, 506], date)).to eq(501 => open_trip, 502 => closing_today)
    end

    it 'returns every driver on a trip when no driver is given' do
      expect(described_class.call(tenant, nil, date).keys).to contain_exactly(501, 502)
    end
  end

  context 'when a driver has two trips covering the date' do
    let!(:latest) { create_trip(501, number: '6002', trip_started_at: Time.zone.local(2026, 11, 24, 8), closed_at: nil) }

    before { create_trip(501, number: '6001', trip_started_at: Time.zone.local(2026, 11, 18, 8), closed_at: nil) }

    it 'returns the trip that started last' do
      expect(described_class.call(tenant, 501, date)).to eq(501 => latest)
    end
  end

  it 'returns nothing without drivers' do
    expect(described_class.call(tenant, [], date)).to eq({})
  end
end
