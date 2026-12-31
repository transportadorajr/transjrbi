require 'rails_helper'

RSpec.describe Copilot::FindNextShipmentsCommand do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }
  let!(:job_position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:origin) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let!(:carioca) { create_driver('CARIOCA', 501) }
  let!(:baiano) { create_driver('BAIANO', 502) }
  let!(:contact) { create(:copilot_contact, :driver, tenant:, driver: carioca.driver) }
  let!(:administrative) { create(:copilot_contact, tenant:) }

  def create_driver(name, code)
    create(:employee, tenant:, name:, legal_id: nil, job_position:, driver: create(:driver, tenant:, code:, display_name: name))
  end

  def create_shipment(**attributes)
    create(:cargo_shipment, tenant:, origin_city: origin, employee: carioca, plate: 'AAA1A01', **attributes)
  end

  def order_numbers(contact, **)
    described_class.call(contact, **)[:shipments].pluck(:order_number)
  end

  context 'with shipments of two drivers and another tenant' do
    let!(:negotiator) { create(:employee, tenant:, name: 'NEGOCIADOR SIGILOSO', legal_id: nil) }
    let!(:employee_contact) { create(:copilot_contact, tenant:, profile_type: 'driver', employee: carioca) }
    let!(:other_tenant) { create(:tenant) }
    let!(:other_driver) { create(:driver, tenant: other_tenant, code: 501) }
    let!(:other_employee) { create(:employee, tenant: other_tenant, driver: other_driver) }
    let!(:other_contact) { create(:copilot_contact, :driver, tenant: other_tenant, driver: other_driver) }

    before do
      create_shipment(order_number: '2', loading_on: Date.new(2026, 12, 18))
      create_shipment(
        order_number: '1', loading_on: Date.new(2026, 12, 15), delivery_on: Date.new(2026, 12, 17), delivery_time: '08:00', recipient_name: 'TUBOS SA',
        unloading_contact_name: 'João', unloading_contact_phone: '11999990000', weight_tons: 27.5, trailer_plate: 'CCC3C33', notes: 'Levar lona', negotiator:, operator: negotiator,
        freight_rate_type: :full, freight_total_cents: 987_654
      )
      create_shipment(order_number: '3', employee: baiano, plate: 'BBB2B02', loading_on: Date.new(2026, 12, 15))
      create_shipment(order_number: '4', loading_on: Date.new(2026, 12, 16), canceled: true)
      create_shipment(order_number: '5', loading_on: Date.new(2026, 12, 16), employee: nil)
      create(:cargo_shipment, tenant: other_tenant, employee: other_employee, order_number: '6', plate: 'AAA1A01', loading_on: Date.new(2026, 12, 16))
    end

    it 'shows the driver the own shipments in the order of loading' do
      result = described_class.call(contact)

      expect(result).to include(status: :ok, shipments_count: 2, last_synced_at: nil)
      expect(result[:shipments].pluck(:order_number)).to eq(%w[1 2])
      expect(result[:shipments].first).to eq(
        order_number: '1', customer: 'CONSOLATA MARIALVA', loading_on: Date.new(2026, 12, 15), origin: 'Maringá/PR', destination: 'São Paulo/SP',
        delivery_on: Date.new(2026, 12, 17), delivery_time: '08:00', recipient: 'TUBOS SA', unloading_contact_name: 'João',
        unloading_contact_phone: '11999990000', weight_tons: 27.5, plate: 'AAA1A01', trailer_plate: 'CCC3C33', notes: 'Levar lona'
      )
    end

    it 'finds the shipments of a contact linked only to the employee' do
      expect(order_numbers(employee_contact)).to eq(%w[1 2])
    end

    it 'answers the plate of another driver like one that does not exist' do
      not_found = { status: :not_found, last_synced_at: nil, shipments_count: 0, shipments: [] }

      expect(described_class.call(contact, plate: 'BBB2B02')).to eq(not_found)
      expect(described_class.call(contact, plate: 'ZZZ9Z99')).to eq(not_found)
      expect(order_numbers(contact, plate: 'aaa-1a01')).to eq(%w[1 2])
    end

    it 'keeps apart the drivers of two tenants with the same code and plate' do
      expect(order_numbers(contact, plate: 'AAA1A01')).to eq(%w[1 2])
      expect(order_numbers(other_contact, plate: 'AAA1A01')).to eq(%w[6])
    end

    it 'shows an administrative contact only the shipments of the plate of the own tenant' do
      expect(order_numbers(administrative, plate: 'BBB-2B02')).to eq(%w[3])
      expect(order_numbers(administrative, plate: 'AAA1A01')).to eq(%w[1 2])
    end

    it 'asks an administrative contact for the plate, unless there is a default one' do
      expect(described_class.call(administrative)).to eq(status: :missing_filter, last_synced_at: nil)

      administrative.update!(default_plate: 'BBB2B02')
      expect(order_numbers(administrative)).to eq(%w[3])
    end

    it 'never reveals the freight, the staff or the name of a driver' do
      results = [described_class.call(contact), described_class.call(administrative, plate: 'AAA1A01')]

      expect(results.to_json).not_to match(/cents|freight|987654|9876\.54|NEGOCIADOR|CARIOCA|BAIANO/)
    end
  end

  context 'when the driver is on a trip' do
    before do
      create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 12))
      create_shipment(order_number: 'carried', destination_state: 'RJ', loading_on: Date.new(2026, 12, 11), delivery_on: Date.new(2026, 12, 15))
      create_shipment(order_number: 'next', loading_on: Date.new(2026, 12, 16))
    end

    it 'does not take the shipment on the truck as the next one' do
      expect(order_numbers(contact)).to eq(%w[next])
      expect(order_numbers(administrative, plate: 'AAA1A01')).to eq(%w[next])
    end
  end

  context 'when the last trip of the driver is closed' do
    before do
      create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 11)).update!(closed_at: Time.zone.local(2026, 12, 13, 18))
      create_shipment(order_number: 'delivered', destination_state: 'RJ', loading_on: Date.new(2026, 12, 12), delivery_on: Date.new(2026, 12, 15))
    end

    it 'does not take the delivered shipment as the next one' do
      expect(described_class.call(contact)[:status]).to eq(:not_found)
      expect(described_class.call(administrative, plate: 'AAA1A01')[:status]).to eq(:not_found)
    end

    context 'with a shipment to load after it' do
      before { create_shipment(order_number: 'next', loading_on: Date.new(2026, 12, 14)) }

      it 'shows only that one' do
        expect(order_numbers(contact)).to eq(%w[next])
        expect(order_numbers(administrative, plate: 'AAA1A01')).to eq(%w[next])
      end
    end
  end

  context 'with more shipments than the limit' do
    before { 6.times { |index| create_shipment(order_number: index.to_s, loading_on: Date.new(2026, 12, 15) + index) } }

    it 'lists the first ones and tells how many there are' do
      expect(described_class.call(contact)[:shipments_count]).to eq(6)
      expect(order_numbers(contact)).to eq(%w[0 1 2 3 4])
    end
  end

  context 'with a driver without an employee' do
    let!(:loose_contact) { create(:copilot_contact, :driver, tenant:) }

    before { create_shipment(employee: nil, forwarding_note: 'TERCEIRO') }

    it 'finds nothing' do
      expect(described_class.call(loose_contact)[:status]).to eq(:not_found)
    end
  end

  context 'with imports of the reports of the trips' do
    before do
      create(:atua_import, tenant:, report_type: 'manifests', status_type: 'succeeded', finished_at: Time.zone.local(2026, 12, 14, 8))
      create(:atua_import, tenant:, report_type: 'transport_documents', status_type: 'succeeded', finished_at: Time.zone.local(2026, 12, 14, 5))
    end

    it 'tells the oldest synchronization' do
      expect(described_class.call(contact)[:last_synced_at]).to eq(Time.zone.local(2026, 12, 14, 5))
    end
  end
end
