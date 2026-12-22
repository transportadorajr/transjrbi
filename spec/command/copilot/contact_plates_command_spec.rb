require 'rails_helper'

RSpec.describe Copilot::ContactPlatesCommand do
  let!(:tenant) { create(:tenant) }

  context 'with a driver' do
    let!(:contact) { create(:copilot_contact, :driver, tenant:) }

    def create_document(**attributes)
      create(:atua_transport_document, tenant:, driver_code: contact.driver.code, **attributes)
    end

    context 'with recent documents' do
      before do
        create_document(plate: 'AAA1A11', trailer_plate: 'BBB2B22', issued_at: 10.days.ago)
        create_document(plate: 'CCC3C33', trailer_plate: 'DDD4D44', issued_at: 2.days.ago)
        create_document(plate: Atua::MapTransportDocumentsCommand::INTERNATIONAL_PLATE, issued_at: 1.day.ago)
        create(:atua_transport_document, tenant:, driver_code: contact.driver.code + 1, plate: 'EEE5E55', issued_at: 1.hour.ago)
      end

      it 'returns the truck and the trailer of the last document of the driver' do
        expect(described_class.call(contact)).to eq(%w[CCC3C33 DDD4D44])
      end

      it 'prefers the default plate of the contact' do
        contact.update!(default_plate: 'FFF6F66')

        expect(described_class.call(contact)).to eq(%w[FFF6F66 DDD4D44])
      end

      it 'narrows to the requested plate only when it belongs to the driver' do
        expect(described_class.call(contact, plate: 'ccc-3c33')).to eq(%w[CCC3C33])
        expect(described_class.call(contact, plate: 'EEE5E55')).to eq([])
      end
    end

    context 'with a document older than 30 days' do
      before { create_document(plate: 'AAA1A11', issued_at: 31.days.ago) }

      it 'ignores it' do
        expect(described_class.call(contact)).to eq([])
      end
    end
  end

  context 'with an administrative contact' do
    let!(:contact) { create(:copilot_contact, tenant:, default_plate: 'AAA1A11') }

    it 'returns the requested plate or the default one' do
      expect(described_class.call(contact, plate: 'zzz-9z99')).to eq(%w[ZZZ9Z99])
      expect(described_class.call(contact)).to eq(%w[AAA1A11])
    end
  end
end
