require 'rails_helper'

RSpec.describe CargoShipmentForm do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let(:rodotrem) { create(:truck_group, tenant:) }
  let(:driver_position) { create(:job_position, tenant:, area_type: 'driver') }
  let(:mechanic_position) { create(:job_position, tenant:, area_type: 'mechanic') }
  let(:carioca) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', job_position: driver_position) }

  def form_with(**attributes)
    described_class.new(tenant:, customer_name: 'consolata  marialva', origin_city_id: maringa.id, destination_state: 'sp',
                        loading_on: Date.new(2026, 12, 14), **attributes)
  end

  describe 'validations' do
    it 'requires the customer, the origin, the destination state and the loading date' do
      form = described_class.new(tenant:)

      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to contain_exactly(:customer_name, :origin_city_id, :destination_state, :loading_on)
    end

    it 'does not accept a weight that is not a positive number' do
      expect(form_with(weight_tons: '0')).not_to be_valid
      expect(form_with(weight_tons: 'trinta')).not_to be_valid
      expect(form_with(weight_tons: '37,5')).to be_valid
    end

    it 'does not accept an origin city or a truck group of another tenant' do
      form = form_with(origin_city_id: create(:city, tenant: other_tenant).id, truck_group_id: create(:truck_group, tenant: other_tenant).id)

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to contain_exactly('Cidade de origem não pertence a esta empresa',
                                                           'Tipo de conjunto não pertence a esta empresa')
    end

    it 'only accepts an active driver as the forwarded employee' do
      mechanic = create(:employee, tenant:, legal_id: nil, job_position: mechanic_position)
      dismissed = create(:employee, tenant:, legal_id: nil, job_position: driver_position, dismissed_on: Date.new(2026, 11, 30))

      expect(form_with(employee_id: carioca.id)).to be_valid
      form = form_with(employee_id: mechanic.id)
      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['Motorista não é um motorista ativo'])
      expect(form_with(employee_id: dismissed.id)).not_to be_valid
    end
  end

  describe '#save' do
    it 'creates the shipment with the normalized fields' do
      form = form_with(destination_city: ' São  Paulo ', weight_tons: '37,5', truck_group_id: rodotrem.id, employee_id: carioca.id,
                       forwarding_note: '  ', notes: "  Carga paletizada\n", prioritized: '1')

      expect { form.save }.to change(CargoShipment, :count).by(1)

      expect(CargoShipment.last).to have_attributes(
        tenant:, customer_name: 'CONSOLATA MARIALVA', origin_city: maringa, destination_city: 'São Paulo', destination_state: 'SP',
        loading_on: Date.new(2026, 12, 14), weight_tons: BigDecimal('37.5'), truck_group: rodotrem, employee: carioca, forwarding_note: nil,
        notes: 'Carga paletizada', prioritized?: true, canceled?: false
      )
    end

    it 'keeps the driver of a shipment after the driver was dismissed' do
      shipment = create(:cargo_shipment, tenant:, origin_city: maringa, employee: carioca)
      carioca.update!(dismissed_on: Date.new(2026, 12, 1))

      form = described_class.for_cargo_shipment(shipment)
      form.assign_attributes(weight_tons: '38')

      expect(form.save).to be(true)
      expect(shipment.reload).to have_attributes(employee: carioca, weight_tons: BigDecimal('38'))
    end
  end
end
