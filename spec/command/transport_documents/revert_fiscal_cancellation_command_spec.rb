require 'rails_helper'

RSpec.describe TransportDocuments::RevertFiscalCancellationCommand do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:) }
  let!(:transport_document) { create(:atua_transport_document, tenant:) }
  let!(:manifest_link) { create(:atua_transport_document_manifest, tenant:, transport_document_code: transport_document.code, manifest_number: '40906') }
  let!(:expense) { create(:atua_expense, tenant:, transport_document_codes: [transport_document.code], cost_object: transport_document) }

  before do
    TransportDocuments::RecordFiscalCancellationCommand.call(transport_document, canceled_on: Date.new(2026, 12, 21), note: 'Refeito', user:)
  end

  it 'brings the document back with its manifest and expense, and clears the record' do
    expect(expense.reload.cost_object).to be_nil

    expect { described_class.call(transport_document) }.to have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

    expect(transport_document.reload).to be_active
    expect(transport_document).to have_attributes(fiscally_canceled_at: nil, fiscal_cancellation_note: nil, fiscal_cancellation_recorded_at: nil,
                                                  fiscal_cancellation_recorded_by: nil)
    expect(manifest_link.reload.removed_from_atua_at).to be_nil
    expect(expense.reload.cost_object).to eq(transport_document)
  end

  it 'keeps a document in disagreement out of the active ones' do
    transport_document.update!(disagreed_at: Time.current)

    described_class.call(transport_document)

    expect(transport_document.reload).not_to be_active
    expect(transport_document).not_to be_fiscally_canceled
  end

  it 'does nothing on a second run' do
    described_class.call(transport_document)

    expect { described_class.call(transport_document) }.not_to have_enqueued_job(FreightExpenses::CalculateJob)
  end
end
