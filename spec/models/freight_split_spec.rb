require 'rails_helper'

RSpec.describe FreightSplit do
  let(:tenant) { create(:tenant) }

  context 'with a split transport document' do
    let!(:document) { create(:atua_transport_document, tenant:, freight_cents: 3_300_000) }
    let!(:split) { create(:freight_split, tenant:, transport_document: document) }

    it 'belongs to the transport document it splits without changing it' do
      expect(document.reload.freight_split).to eq(split)
      expect(split).to have_attributes(fleet_amount: Money.from_cents(1_500_000), international_amount: Money.from_cents(1_800_000))
      expect(document.freight_cents).to eq(3_300_000)
    end

    it 'allows a single split per transport document' do
      expect { create(:freight_split, tenant:, transport_document: document) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe 'period scopes' do
    let!(:september) do
      create(:freight_split, tenant:, transport_document: create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 9, 30, 23)))
    end
    let!(:october) do
      create(:freight_split, tenant:, transport_document: create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 10, 1, 8)))
    end
    let!(:november) do
      create(:freight_split, tenant:, transport_document: create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 11, 1, 0, 30)))
    end

    it 'keeps the splits of the CT-es issued from the start date' do
      expect(described_class.by_period_start(Date.new(2026, 10, 1))).to contain_exactly(october, november)
    end

    it 'keeps the splits of the CT-es issued until the end of the end date' do
      expect(described_class.by_period_end(Date.new(2026, 10, 31))).to contain_exactly(september, october)
    end

    it 'combines both dates into a period' do
      expect(described_class.by_period_start(Date.new(2026, 10, 1)).by_period_end(Date.new(2026, 10, 31))).to contain_exactly(october)
    end
  end
end
