require 'rails_helper'

RSpec.describe CargoShipmentAssignmentForm do
  let(:tenant) { create(:tenant) }
  let(:driver_position) { create(:job_position, tenant:, area_type: 'driver') }
  let(:carioca) { create(:employee, tenant:, job_position: driver_position) }
  let(:shipment) { create(:cargo_shipment, tenant:, delivery_time: '07:00') }

  def form_with(**attributes)
    described_class.new(cargo_shipment: shipment, **attributes)
  end

  it 'links the driver and the normalized plate and keeps the shipment data' do
    expect(form_with(employee_id: carioca.id, plate: 'rhj-4e07').save).to be(true)
    expect(shipment.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07', delivery_time: '07:00', status: :forwarded)
  end

  it 'requires the plate for a driver but not for a third party' do
    form = form_with(employee_id: carioca.id)

    expect(form).not_to be_valid
    expect(form.errors.attribute_names).to eq([:plate])
    expect(form_with(forwarding_note: 'AMARAL BIGOLIN')).to be_valid
  end

  it 'requires a driver or a third party for an open shipment' do
    form = form_with(plate: 'RHJ4E07')

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to eq(['Escolha um motorista da frota ou escreva o terceiro que vai carregar.'])
  end

  context 'with employees who are not active drivers of the tenant' do
    let!(:mechanic) { create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'mechanic')) }
    let!(:stranger) do
      other_tenant = create(:tenant)
      create(:employee, tenant: other_tenant, legal_id: nil, job_position: create(:job_position, tenant: other_tenant, area_type: 'driver'))
    end

    it 'does not accept them' do
      [mechanic, stranger].each do |employee|
        form = form_with(employee_id: employee.id, plate: 'RHJ4E07')

        expect(form).not_to be_valid
        expect(form.errors.attribute_names).to eq([:employee_id])
      end
    end
  end

  context 'when the shipment is already forwarded' do
    let(:gilson) { create(:employee, tenant:, legal_id: nil, job_position: driver_position) }
    let(:shipment) { create(:cargo_shipment, tenant:, employee: carioca, plate: 'RHJ4E07') }

    it 'requires the reason to replace the driver or the plate and to remove the forwarding' do
      [{ employee_id: gilson.id, plate: 'RHJ4E07' }, { employee_id: carioca.id, plate: 'BBB2B22' }, {}].each do |change|
        form = form_with(**change)

        expect(form.save).to be_nil
        expect(form.errors.full_messages).to eq(['Motivo não pode ficar em branco'])
      end
      expect(shipment.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07')
    end

    it 'records the reason of the replacement' do
      expect(form_with(employee_id: gilson.id, plate: 'BBB2B22', change_reason_type: 'other', change_reason_note: ' Troca  de turno ').save).to be(true)
      expect(shipment.reload).to have_attributes(employee: gilson, plate: 'BBB2B22')
      expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'other', change_reason_note: 'Troca de turno')
    end

    it 'brings only the stored values that are filled in' do
      expect(form_with(plate: 'BBB2B22').stored_values).to eq('employee_id' => carioca.id, 'plate' => 'RHJ4E07')
    end

    it 'does not require it when nothing changes' do
      expect(form_with(employee_id: carioca.id, plate: 'rhj-4e07')).to be_valid
    end
  end

  context 'when the shipment is forwarded to a driver dismissed later' do
    let(:shipment) { create(:cargo_shipment, tenant:, employee: carioca, plate: 'RHJ4E07') }

    before { carioca.update!(dismissed_on: Date.yesterday) }

    it 'keeps the driver and changes the plate' do
      form = described_class.for_cargo_shipment(shipment)
      form.assign_attributes(plate: 'BBB2B22', change_reason_type: 'mechanical_problem')

      expect(form.save).to be(true)
      expect(shipment.reload).to have_attributes(employee: carioca, plate: 'BBB2B22')
    end

    it 'opens the shipment again when everything is cleared' do
      expect(form_with(employee_id: '', plate: '', forwarding_note: '', change_reason_type: 'driver_request').save).to be(true)
      expect(shipment.reload.status).to eq(:open)
    end
  end
end
