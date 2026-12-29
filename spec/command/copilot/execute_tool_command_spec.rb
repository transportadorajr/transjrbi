require 'rails_helper'

RSpec.describe Copilot::ExecuteToolCommand do
  let!(:tenant) { create(:tenant) }

  context 'with an active driver' do
    let!(:contact) { create(:copilot_contact, :driver, tenant:) }
    let!(:document) { create(:atua_transport_document, tenant:, driver_code: contact.driver.code, issued_at: 1.day.ago) }
    let!(:other_document) { create(:atua_transport_document, tenant:, driver_code: contact.driver.code + 1, issued_at: 1.day.ago) }

    before { create(:copilot_faq, tenant:) }

    it 'runs the requested tool' do
      orders = described_class.call(contact, 'ordens_e_infos', { 'number' => document.number })

      expect(orders[:documents_without_manifest].pluck(:number)).to eq([document.number])
      expect(described_class.call(contact, 'agenda_manutencao')[:status]).to eq(:not_found)
      expect(described_class.call(contact, 'duvidas_frequentes', { 'question' => 'comprovante' })[:status]).to eq(:ok)
    end

    context 'with the next shipment of another driver' do
      let!(:other_employee) { create(:employee, tenant:, driver: create(:driver, tenant:)) }

      before { create(:cargo_shipment, tenant:, employee: other_employee, plate: 'BBB2B02', loading_on: 1.day.from_now) }

      it 'does not let the arguments reach it' do
        arguments = { 'plate' => 'BBB2B02', 'employee_id' => other_employee.id, 'driver_id' => other_employee.driver_id }

        expect(described_class.call(contact, 'proxima_carga', arguments)).to include(status: :not_found, shipments: [])
      end
    end

    context 'with contacts of two tenants to call an attendant' do
      let!(:conversation) { create(:copilot_conversation, contact:) }
      let!(:attendant) { create(:copilot_contact, tenant:) }
      let!(:other_attendant) { create(:copilot_contact) }

      it 'warns only the tenant of the contact, whatever the arguments' do
        arguments = { 'reason' => 'Descarga', 'tenant_id' => other_attendant.tenant_id, 'contact_id' => other_attendant.id }

        expect(described_class.call(contact, 'falar_com_atendente', arguments)).to eq(status: :requested)
        expect(conversation.reload.attendant_requested_at).to be_present
        expect(Whatsapp::SendMessageJob).to have_been_enqueued.once
        expect(Whatsapp::SendMessageJob).to have_been_enqueued
          .with(hash_including(phone: "+#{attendant.phone}", tenant_id: tenant.id, text: include(contact.name, 'Descarga')))
      end
    end

    it 'ignores arguments the tool does not declare' do
      orders = described_class.call(contact, 'ordens_e_infos', { 'driver_code' => other_document.driver_code, 'tenant_id' => 0 })

      expect(orders[:documents_without_manifest].pluck(:number)).to eq([document.number])
    end

    context 'when the employee of the driver is inactive' do
      before { create(:employee, tenant:, driver: contact.driver, activated: false) }

      it 'refuses every tool' do
        expect(described_class::TOOLS.keys.map { |name| described_class.call(contact, name) }).to all(eq(status: :no_access))
      end
    end

    it 'refuses an unknown tool' do
      expect(described_class.call(contact, 'destroy_all')).to eq(status: :unknown_tool)
    end

    it 'answers nothing to a deactivated contact' do
      contact.update!(activated: false)

      expect(described_class::TOOLS.keys.map { |name| described_class.call(contact, name) }).to all(eq(status: :no_access))
    end

    it 'answers nothing when the driver was removed' do
      contact.driver.destroy!

      expect(described_class.call(contact.reload, 'ordens_e_infos')).to eq(status: :no_access)
    end
  end

  it 'describes every tool to the AI with strict parameters' do
    definitions = described_class.definitions

    expect(definitions.map(&:name)).to eq(described_class::TOOLS.keys)
    expect(definitions.map { |tool| tool.parameters[:required] }).to eq([%w[plate number], %w[plate], %w[plate], %w[question], %w[reason]])
    expect(definitions).to all(have_attributes(strict: true))
    expect(definitions.map(&:to_json).join).not_to include('Translation missing')
  end

  it 'answers nothing without a contact' do
    expect(described_class.call(nil, 'duvidas_frequentes')).to eq(status: :no_access)
  end
end
