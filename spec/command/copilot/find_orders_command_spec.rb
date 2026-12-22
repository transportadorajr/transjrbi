require 'rails_helper'

RSpec.describe Copilot::FindOrdersCommand do
  let!(:tenant) { create(:tenant) }
  let!(:contact) { create(:copilot_contact, :driver, tenant:) }
  let!(:other_contact) { create(:copilot_contact, :driver, tenant:) }
  let!(:administrative) { create(:copilot_contact, tenant:) }

  def create_document(driver, manifest: nil, **attributes)
    document = create(:atua_transport_document, tenant: driver.tenant, driver_code: driver.code, issued_at: 2.days.ago, **attributes)
    link(manifest, document) if manifest
    document
  end

  def link(manifest, document)
    create(:atua_manifest_document, tenant: manifest.tenant, manifest_code: manifest.code, transport_document_number: document.number,
                                    transport_document_series: document.series, branch_name: document.branch_name)
  end

  def create_manifest(tenant: contact.tenant, on: 2.days.ago.to_date, **attributes)
    create(:atua_manifest, tenant:, issued_on: on, departure_on: on, **attributes)
  end

  context 'with a manifest shared by two drivers' do
    let!(:manifest) { create_manifest(plate: 'RHJ4E07') }
    let!(:document) do
      create_document(contact.driver, manifest:, plate: 'RHJ4E07', sender_name: 'USIMINAS', recipient_name: 'CLIENTE A', origin_city: 'IPATINGA',
                                      origin_state: 'MG', destination_city: 'CURITIBA', destination_state: 'PR', weight_kg: 1_000)
    end
    let!(:other_document) { create_document(other_contact.driver, manifest:, plate: 'RHJ4E07', recipient_name: 'CLIENTE B', destination_city: 'SANTOS') }

    it 'shows each driver only their own documents' do
      result = described_class.call(contact)

      expect(result).to include(status: :ok, manifests_count: 1, documents_without_manifest_count: 0)
      expect(result[:manifests].sole).to include(number: manifest.number, in_progress: false, departure_on: manifest.departure_on, plate: 'RHJ4E07')
      expect(result[:manifests].sole[:documents].sole).to include(
        number: document.number, sender: 'USIMINAS', recipient: 'CLIENTE A', origin: 'IPATINGA/MG', destination: 'CURITIBA/PR', weight_kg: 1_000,
      )
      expect(described_class.call(other_contact)[:manifests].sole[:documents].pluck(:number)).to eq([other_document.number])
    end

    it 'never reveals monetary values or another driver' do
      output = described_class.call(contact).to_json

      expect(output).not_to match(/cents|freight|driver/)
      expect(output).not_to include('CLIENTE B', 'SANTOS', other_document.number)
    end

    it 'does not find the document of another driver by its number' do
      expect(described_class.call(contact, number: other_document.number)).to include(status: :not_found, manifests: [], documents_without_manifest: [])
    end

    it 'shows an administrative contact every document of the plate' do
      documents = described_class.call(administrative, plate: 'rhj-4e07')[:manifests].sole[:documents]

      expect(documents.pluck(:number)).to contain_exactly(document.number, other_document.number)
    end
  end

  context 'with orders of another driver only' do
    let!(:manifest) { create_manifest(plate: 'EEE5E55') }

    before do
      create_document(other_contact.driver, manifest:, plate: 'EEE5E55')
      create_document(other_contact.driver, plate: 'EEE5E55')
    end

    it 'answers as if they did not exist' do
      missing = described_class.call(contact, number: '999999')

      expect(described_class.call(contact)).to eq(missing)
      expect(described_class.call(contact, plate: 'EEE5E55')).to eq(missing)
      expect(described_class.call(contact, number: manifest.number)).to eq(missing)
      expect(missing[:status]).to eq(:not_found)
    end
  end

  context 'with a document without driver and a contact whose driver was removed' do
    before do
      create(:atua_transport_document, tenant:, driver_code: nil, issued_at: 1.day.ago)
      contact.driver.destroy!
    end

    it 'shows nothing to the contact' do
      expect(described_class.call(contact.reload)[:status]).to eq(:not_found)
    end
  end

  context 'with the same driver code in another tenant' do
    let!(:other_driver) { create(:driver, code: contact.driver.code) }

    before { create_document(other_driver, manifest: create_manifest(tenant: other_driver.tenant)) }

    it 'shows only the orders of the tenant of the contact' do
      expect(described_class.call(contact)).to include(status: :not_found, manifests_count: 0, documents_without_manifest_count: 0)
    end
  end

  context 'with orders inside and outside the last 30 days' do
    let!(:old_manifest) { create_manifest(on: 40.days.ago.to_date) }
    let!(:old_document) { create_document(contact.driver, manifest: old_manifest, issued_at: 40.days.ago) }
    let!(:old_loose_document) { create_document(contact.driver, issued_at: 40.days.ago) }
    let!(:loose_document) { create_document(contact.driver) }

    it 'lists only the recent ones' do
      result = described_class.call(contact)

      expect(result[:manifests]).to be_empty
      expect(result[:documents_without_manifest].pluck(:number)).to eq([loose_document.number])
    end

    it 'finds an old order by the number of the manifest or of the document' do
      expect(described_class.call(contact, number: old_manifest.number)[:manifests].pluck(:number)).to eq([old_manifest.number])
      expect(described_class.call(contact, number: "CT-e #{old_document.number}")[:manifests].pluck(:number)).to eq([old_manifest.number])
      expect(described_class.call(contact, number: old_loose_document.number)[:documents_without_manifest].pluck(:number)).to eq([old_loose_document.number])
    end
  end

  context 'with invalid orders' do
    let!(:canceled_manifest) { create_manifest(status: 'Cancelado') }
    let!(:document) { create_document(contact.driver, manifest: canceled_manifest) }

    before do
      create_document(contact.driver, canceled_at: 1.day.ago)
      create_document(contact.driver, removed_from_atua_at: 1.day.ago)
      create_document(contact.driver, vehicle_sale: true)
      create_document(contact.driver, issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT)
    end

    it 'keeps the document of a canceled manifest as one without manifest' do
      result = described_class.call(contact)

      expect(result[:manifests]).to be_empty
      expect(result[:documents_without_manifest].pluck(:number)).to eq([document.number])
    end
  end

  context 'with more orders than the limit' do
    before do
      (described_class::LIMIT + 1).times do
        create_document(contact.driver, manifest: create_manifest)
        create_document(contact.driver)
      end
    end

    it 'lists the limit and tells the total' do
      result = described_class.call(contact)

      expect(result).to include(manifests_count: 11, documents_without_manifest_count: 11)
      expect(result[:manifests].size).to eq(10)
      expect(result[:documents_without_manifest].size).to eq(10)
    end
  end

  context 'with a late import of the manifests' do
    before do
      create(:atua_import, tenant:, report_type: 'transport_documents', status_type: 'succeeded', finished_at: Time.zone.local(2026, 12, 21, 14))
      create(:atua_import, tenant:, report_type: 'manifests', status_type: 'succeeded', finished_at: Time.zone.local(2026, 12, 20, 9))
      create(:atua_import, tenant:, report_type: 'customers', status_type: 'succeeded', finished_at: Time.zone.local(2026, 12, 21, 15))
    end

    it 'tells the oldest synchronization of the two reports' do
      expect(described_class.call(contact)[:last_synced_at]).to eq(Time.zone.local(2026, 12, 20, 9))
    end
  end

  it 'asks an administrative contact for a plate or a number' do
    expect(described_class.call(administrative)).to eq(status: :missing_filter, last_synced_at: nil)
  end
end
