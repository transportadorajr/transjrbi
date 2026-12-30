require 'rails_helper'

RSpec.describe TransportDocumentFiscalCancellationForm do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:) }
  let!(:transport_document) { create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 10, 7, 20, 28)) }

  before { travel_to Time.zone.local(2026, 12, 21, 14) }

  def form(**attributes)
    described_class.new(transport_document:, user:, canceled_on: '2026-12-21', **attributes)
  end

  it 'records the cancellation of the document' do
    expect(form(note: ' Refeito no 76669 ').save).to be(true)

    expect(transport_document.reload).to have_attributes(
      fiscally_canceled_at: Time.zone.local(2026, 12, 21), fiscal_cancellation_note: 'Refeito no 76669', fiscal_cancellation_recorded_by: user,
    )
  end

  it 'requires the date' do
    invalid = form(canceled_on: '')

    expect(invalid.save).to be_falsey
    expect(invalid.errors.of_kind?(:canceled_on, :blank)).to be(true)
  end

  it 'refuses a date in the future or before the issue, and accepts the day of the issue' do
    expect(form(canceled_on: '2026-12-22').tap(&:valid?).errors[:canceled_on]).to eq(['não pode ser no futuro'])
    expect(form(canceled_on: '2026-10-06').tap(&:valid?).errors[:canceled_on]).to eq(['não pode ser antes da emissão do CT-e'])
    expect(form(canceled_on: '2026-10-07')).to be_valid
  end

  it 'refuses a note longer than the limit' do
    expect(form(note: 'a' * 256)).not_to be_valid
  end

  it 'refuses a CE, which does not exist in the SEFAZ' do
    transport_document.update!(document_kind: 'ce')

    expect(form.tap(&:valid?).errors[:base]).to eq(['Este CT-e não pode ser marcado como cancelado na SEFAZ.'])
  end
end
