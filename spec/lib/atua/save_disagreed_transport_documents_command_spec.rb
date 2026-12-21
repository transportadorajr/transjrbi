require 'rails_helper'

RSpec.describe Atua::SaveDisagreedTransportDocumentsCommand do
  let(:tenant) { create(:tenant) }
  let(:import) do
    create(:atua_import, tenant:, report_type: 'disagreed_transport_documents', status_type: 'running',
                         start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 13))
  end
  let(:spreadsheet) { read_atua_fixture(:transport_documents) }
  let(:listed_code) { Atua::MapTransportDocumentsCommand.call(tenant, spreadsheet).first[:code] }

  context 'with documents of the period listed and no longer listed as disagreed' do
    let!(:listed) { create(:atua_transport_document, tenant:, code: listed_code, number: '76185', issued_at: Time.zone.local(2026, 10, 5, 9)) }
    let!(:no_longer_listed) do
      create(:atua_transport_document, tenant:, code: 999_001, number: '76190', issued_at: Time.zone.local(2026, 10, 6, 9),
                                       disagreed_at: Time.zone.local(2026, 10, 7))
    end
    let!(:outside_period) do
      create(:atua_transport_document, tenant:, code: 999_002, number: '76100', issued_at: Time.zone.local(2026, 9, 20, 9),
                                       disagreed_at: Time.zone.local(2026, 9, 21))
    end

    it 'marks the listed document as disagreed and leaves it out of the active ones' do
      result = described_class.call(import, spreadsheet)

      expect(result).to have_attributes(inserted: 0, updated: 2, removed: 0, warning: nil)
      expect(listed.reload).to be_disagreed
      expect(listed.removed_from_atua_at).to be_present
      expect(tenant.atua_transport_documents.active.where(number: '76185')).to be_empty
    end

    it 'clears the mark of the document of the period that is no longer listed' do
      described_class.call(import, spreadsheet)

      expect(no_longer_listed.reload).not_to be_disagreed
    end

    it 'keeps the mark of a document outside the imported period' do
      described_class.call(import, spreadsheet)

      expect(outside_period.reload).to be_disagreed
    end
  end

  context 'with an import without a period' do
    let(:import) { create(:atua_import, tenant:, report_type: 'disagreed_transport_documents', status_type: 'running', start_date: nil, end_date: nil) }

    it 'changes nothing and warns about the missing period' do
      result = described_class.call(import, spreadsheet)

      expect(result).to have_attributes(updated: 0, warning: I18n.t('atua.warnings.missing_period'))
    end
  end
end
