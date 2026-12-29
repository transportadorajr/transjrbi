require 'rails_helper'

RSpec.describe CargoShipmentCancellationForm do
  let!(:tenant) { create(:tenant) }

  context 'when the shipment is active' do
    let!(:shipment) { create(:cargo_shipment, tenant:) }

    it 'cancels the shipment and records the reason in the history' do
      form = described_class.new(cargo_shipment: shipment, change_reason_type: 'no_vehicle', change_reason_note: '  Sem   sider ')

      expect(form.save).to be(true)
      expect(shipment.reload).to be_canceled
      expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'no_vehicle', change_reason_note: 'Sem sider')
    end

    it 'requires a known reason' do
      form = described_class.new(cargo_shipment: shipment, change_reason_type: '')
      expect(form.save).to be_nil
      expect(form.errors.full_messages).to eq(['Motivo não pode ficar em branco'])

      expect(described_class.new(cargo_shipment: shipment, change_reason_type: 'rain')).not_to be_valid
      expect(shipment.reload).not_to be_canceled
    end

    it 'requires the details only for another reason, up to 255 characters' do
      form = described_class.new(cargo_shipment: shipment, change_reason_type: 'other', change_reason_note: ' ')
      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['Detalhes do motivo não pode ficar em branco'])

      expect(described_class.new(cargo_shipment: shipment, change_reason_type: 'customer_request')).to be_valid
      expect(described_class.new(cargo_shipment: shipment, change_reason_type: 'other', change_reason_note: 'a' * 255)).to be_valid
      expect(described_class.new(cargo_shipment: shipment, change_reason_type: 'other', change_reason_note: 'a' * 256)).not_to be_valid
    end
  end

  context 'when the shipment is already canceled' do
    let!(:shipment) { create(:cargo_shipment, tenant:, canceled_at: Time.current) }

    it 'reports it instead of asking for the reason' do
      form = described_class.new(cargo_shipment: shipment)

      expect { form.save }.not_to change(CargoShipmentVersion, :count)
      expect(form.errors.full_messages).to eq(['Esta carga já está cancelada.'])
    end
  end
end
