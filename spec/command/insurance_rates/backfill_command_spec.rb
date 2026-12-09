require 'rails_helper'

RSpec.describe InsuranceRates::BackfillCommand do
  let(:tenant) { create(:tenant) }

  context 'with transport documents' do
    let!(:document) do
      create(:atua_transport_document, tenant:, goods_value_cents: 838_998, freight_cents: 55_504, issued_at: Time.zone.local(2026, 9, 3, 8))
    end

    before do
      create(:atua_transport_document, tenant:, issued_at: Time.zone.local(2026, 9, 2, 23, 30))
      manifest = create(:atua_manifest, tenant:)
      create(:atua_transport_document_manifest, tenant:, transport_document_code: document.code, manifest_number: manifest.number,
                                                branch_name: manifest.branch_name)
    end

    it 'creates the default rate in force since the first transport document and calculates the insurance' do
      expect { described_class.call(tenant) }.to change(InsuranceRate, :count).by(1)

      expect(InsuranceRate.find_by!(tenant:)).to have_attributes(
        valid_from: Date.new(2026, 9, 2), insurance_percentage: BigDecimal('0.022'), international_insurance_percentage: BigDecimal('0.065'),
        iof_percentage: BigDecimal('7.38')
      )
      expect(FreightExpense.insurance.find_by!(transport_document: document).amount_cents).to eq(185)
    end

    it 'can run again without duplicating the rate' do
      rate = described_class.call(tenant)

      expect { expect(described_class.call(tenant)).to eq(rate) }.not_to change(InsuranceRate, :count)
    end

    it 'returns the first rate when the tenant has several validities' do
      first = create(:insurance_rate, tenant:, valid_from: Date.new(2026, 9, 1))
      create(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 1))

      expect { expect(described_class.call(tenant)).to eq(first) }.not_to change(InsuranceRate, :count)
    end
  end

  context 'without transport documents' do
    around { |example| travel_to(Time.zone.local(2026, 12, 9, 12)) { example.run } }

    it 'creates the default rate in force since today' do
      expect(described_class.call(tenant)).to have_attributes(valid_from: Date.new(2026, 12, 9))
    end
  end
end
