require 'rails_helper'

RSpec.describe TransportDocuments::RecordFiscalCancellationCommand do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:) }
  let!(:transport_document) { create(:atua_transport_document, tenant:, number: '74370') }
  let!(:replacement) { create(:atua_transport_document, tenant:, number: '76669') }
  let!(:manifest_link) { create(:atua_transport_document_manifest, tenant:, transport_document_code: transport_document.code, manifest_number: '40906') }
  let!(:freight_expense) { create(:freight_expense, tenant:, transport_document:) }

  def record(note: 'Refeito', canceled_on: Date.new(2026, 12, 21))
    described_class.call(transport_document, canceled_on:, note:, user:)
  end

  it 'leaves only the replacement among the active documents and recalculates the freight expenses' do
    expect { record }.to have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

    expect(tenant.atua_transport_documents.active).to contain_exactly(replacement)
    expect(transport_document).to have_attributes(fiscally_canceled_at: Time.zone.local(2026, 12, 21), fiscal_cancellation_note: 'Refeito',
                                                  fiscal_cancellation_recorded_by: user, fiscal_cancellation_recorded_at: be_present)
    expect(manifest_link.reload.removed_from_atua_at).to be_present
    expect(FreightExpense.exists?(freight_expense.id)).to be(false)
  end

  it 'keeps the first record when it runs again' do
    record

    expect { record(note: 'Outra', canceled_on: Date.new(2026, 12, 22)) }.not_to have_enqueued_job(FreightExpenses::CalculateJob)
    expect(transport_document.reload.fiscal_cancellation_note).to eq('Refeito')
  end
end
