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

  it 'saves the normalized plate of the trailer, which is optional' do
    expect(form_with(employee_id: carioca.id, plate: 'RHJ4E07', trailer_plate: 'bbb-2b22').save).to be(true)
    expect(shipment.reload.trailer_plate).to eq('BBB2B22')
    expect(form_with(employee_id: carioca.id, plate: 'RHJ4E07', trailer_plate: 'ABC').tap(&:validate).errors.full_messages)
      .to include('Placa da carreta não é uma placa válida')
  end

  it 'requires the plate for a driver' do
    form = form_with(employee_id: carioca.id)

    expect(form).not_to be_valid
    expect(form.errors.attribute_names).to eq([:plate])
  end

  it 'requires a driver for an open shipment' do
    form = form_with(plate: 'RHJ4E07')

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to eq(['Escolha o motorista que vai carregar.'])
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

  context 'when there is a third party driver' do
    let!(:third_party) do
      create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'third_party_driver'))
    end

    it 'offers and accepts the third party like a driver of the fleet' do
      expect(form_with.drivers).to include(third_party)
      expect(form_with(employee_id: third_party.id, plate: 'TER1A11').save).to be(true)
      expect(shipment.reload).to have_attributes(employee: third_party, plate: 'TER1A11', status: :forwarded)
    end

    it 'does not offer the third party after being deactivated' do
      third_party.update!(activated: false)

      expect(form_with(employee_id: third_party.id, plate: 'TER1A11')).not_to be_valid
    end
  end

  context 'when the third party was written in the shipment before' do
    let(:shipment) { create(:cargo_shipment, tenant:, forwarding_note: 'AMARAL BIGOLIN') }

    it 'replaces it by the driver only with the reason' do
      form = form_with(employee_id: carioca.id, plate: 'RHJ4E07')

      expect(form.stored_values).to eq('forwarding_note' => 'AMARAL BIGOLIN')
      expect(form.save).to be_nil
      form.change_reason_type = 'logistics_adjustment'
      expect(form.save).to be(true)
      expect(shipment.reload).to have_attributes(employee: carioca, forwarding_note: nil)
    end

    it 'does not lose it when only the plate of the trailer is informed' do
      expect(form_with(trailer_plate: 'BBB2B22', change_reason_type: 'logistics_adjustment').save).to be_falsey
      expect(shipment.reload.forwarding_note).to eq('AMARAL BIGOLIN')
    end
  end

  context 'when the shipment has the plate of the trailer' do
    let(:shipment) { create(:cargo_shipment, tenant:, employee: carioca, plate: 'RHJ4E07') }

    it 'requires the reason to replace it but not to fill it in' do
      expect(form_with(employee_id: carioca.id, plate: 'RHJ4E07', trailer_plate: 'BBB2B22').save).to be(true)
      expect(form_with(employee_id: carioca.id, plate: 'RHJ4E07', trailer_plate: 'CCC3C33').save).to be_nil
      expect(shipment.reload.trailer_plate).to eq('BBB2B22')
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
      expect(form_with(employee_id: '', plate: '', trailer_plate: '', change_reason_type: 'driver_request').save).to be(true)
      expect(shipment.reload.status).to eq(:open)
    end
  end
end
