require 'rails_helper'

RSpec.describe CargoShipmentForwardingForm do
  let!(:tenant) { create(:tenant) }
  let!(:driver_position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:north) { create(:macro_region, tenant:, name: 'NORTE DO PARANÁ', state: 'PR', city_names: ['Maringá']) }
  let!(:ls) { create(:truck_group, :ls, tenant:) }
  let!(:rodotrem) { create(:truck_group, tenant:) }
  let(:maringa) { tenant.cities.find_by!(name: 'Maringá') }
  let!(:carioca) do
    create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', legal_id: nil, job_position: driver_position,
                      driver: create(:driver, tenant:, code: 501))
  end

  around { |example| travel_to(Time.zone.local(2026, 12, 14, 10)) { example.run } }

  before do
    allow(Gerensat::TripEstimatesCommand).to receive(:call).and_return({})
    manifest = create(:atua_manifest, tenant:, trip_started_at: Time.zone.local(2026, 12, 12, 8), closed_at: nil)
    document = create(:atua_transport_document, tenant:, driver_code: 501, axles: 9)
    create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                    destination_city: 'Maringá', destination_state: 'PR')
  end

  def form_with(**attributes)
    described_class.new(tenant:, employee_id: carioca.id, macro_region_id: north.id.to_s, **attributes)
  end

  context 'with an open shipment that accepts the truck' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, truck_group: rodotrem) }

    it 'forwards the shipment to the driver' do
      expect(form_with(cargo_shipment_id: shipment.id).save).to be(true)
      expect(shipment.reload).to have_attributes(employee: carioca, status: :forwarded)
    end
  end

  context 'with a shipment that asks for another truck group' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, truck_group: ls) }

    it 'does not forward the shipment' do
      form = form_with(cargo_shipment_id: shipment.id)

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Carga não está aberta ou não aceita este caminhão'])
      expect(shipment.reload.employee).to be_nil
    end
  end

  context 'with a shipment already forwarded' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, forwarding_note: 'AMARAL BIGOLIN') }

    it 'does not forward the shipment again' do
      expect(form_with(cargo_shipment_id: shipment.id).save).to be_falsey
      expect(shipment.reload).to have_attributes(employee: nil, forwarding_note: 'AMARAL BIGOLIN')
    end
  end

  context 'with an employee who is not a driver' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }
    let!(:mechanic) { create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'mechanic')) }

    it 'requires an active driver' do
      form = form_with(employee_id: mechanic.id, cargo_shipment_id: shipment.id)

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Motorista não é um motorista ativo'])
    end
  end

  it 'requires the shipment' do
    form = form_with

    expect(form).not_to be_valid
    expect(form.errors.attribute_names).to eq([:cargo_shipment_id])
  end
end
