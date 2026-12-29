require 'rails_helper'

RSpec.describe NetFreight do
  let(:tenant) { create(:tenant) }
  let!(:document) do
    create(:atua_transport_document, tenant:, branch_code: 2, freight_cents: 1_000_000, weight_freight_cents: 850_000, toll_cents: 30_000,
                                     icms_cents: 120_000)
  end
  let!(:voucher_document) do
    create(:atua_transport_document, tenant:, freight_cents: 200_000, weight_freight_cents: 200_000, toll_cents: 15_000, icms_cents: 0)
  end
  let!(:canceled) do
    create(:atua_transport_document, tenant:, freight_cents: 500_000, weight_freight_cents: 480_000, toll_cents: 20_000,
                                     canceled_at: Time.current)
  end
  let!(:commission) { create(:freight_expense, tenant:, transport_document: document, amount_cents: 18_000) }
  let!(:tonnage) { create(:freight_expense, :tonnage, tenant:, transport_document: document, amount_cents: 40_853) }
  let!(:insurance_rate) { create(:insurance_rate, tenant:) }
  let!(:insurance) do
    create(:freight_expense, :insurance, tenant:, insurance_rate:, transport_document: document, amount_cents: 9_734,
                                         international_percentage: BigDecimal('0.065'), international_insurance_cents: 6_860, iof_cents: 552)
  end
  let!(:tarp_lining) { create(:freight_expense, :tarp_lining, tenant:, transport_document: document) }
  let!(:fuel) { create(:freight_expense, :fuel, tenant:, transport_document: document, amount_cents: 300_000) }
  let!(:canceled_fuel) { create(:freight_expense, :fuel, tenant:, transport_document: canceled, amount_cents: 150_000) }
  let!(:canceled_insurance) do
    create(:freight_expense, :insurance, tenant:, insurance_rate:, transport_document: canceled, amount_cents: 1_000)
  end
  let!(:unload) do
    create(:atua_expense, tenant:, cost_object: document, total_cents: 45_000)
  end
  let!(:removed_unload) do
    create(:atua_expense, tenant:, cost_object: document, total_cents: 10_000, removed_from_atua_at: Time.current)
  end

  let!(:toll_voucher) { create(:atua_toll_voucher, tenant:, transport_document_number: document.number, branch_code: 2, toll_cents: 58_500) }
  let!(:canceled_toll_voucher) do
    create(:atua_toll_voucher, tenant:, transport_document_number: document.number, branch_code: 2, toll_cents: 7_000, canceled_on: Date.new(2026, 10, 2))
  end

  it 'subtracts the commissions, the tonnage costs, the national and international cargo insurance, the tarp lining, the fuel, the Atua expenses and the toll of the transport document, ahead of its vouchers, from the valid transport documents' do
    net_freight = described_class.for(tenant.atua_transport_documents)

    expect(net_freight.freight).to eq(Money.from_cents(1_200_000))
    expect(net_freight.commission).to eq(Money.from_cents(18_000))
    expect(net_freight.tonnage).to eq(Money.from_cents(40_853))
    expect(net_freight.insurance).to eq(Money.from_cents(2_322))
    expect(net_freight.international_insurance).to eq(Money.from_cents(7_412))
    expect(net_freight.tarp_lining).to eq(Money.from_cents(5_500))
    expect(net_freight.fuel).to eq(Money.from_cents(300_000))
    expect(net_freight.expenses).to eq(Money.from_cents(45_000))
    expect(net_freight.toll).to eq(Money.from_cents(30_000))
    expect(net_freight.net).to eq(Money.from_cents(750_913))
  end

  it 'adds the manifest freight of the transport documents missing from Atua to the gross and the net freight' do
    net_freight = described_class.for(tenant.atua_transport_documents, missing_documents_freight: Money.from_cents(225_105))

    expect(net_freight.freight).to eq(Money.from_cents(1_425_105))
    expect(net_freight.net).to eq(Money.from_cents(976_018))
  end

  context 'with the bank anticipation of a transport document' do
    before { create(:freight_expense, :anticipation, tenant:, transport_document: document, amount_cents: 12_361) }

    it 'subtracts it once, with the same net freight in the card and in the listings' do
      documents = tenant.atua_transport_documents.where(id: document.id)
      net_freight = described_class.for(documents)

      expect(net_freight.anticipation).to eq(Money.from_cents(12_361))
      expect(net_freight.net).to eq(Money.from_cents(538_552))
      expect(documents.with_freight_totals.first[:net_cents]).to eq(538_552)
    end
  end

  context 'with the employer INSS of a third party driver' do
    before { create(:freight_expense, :employer_inss, tenant:, transport_document: document, amount_cents: 21_678) }

    it 'subtracts it, with the same net freight in the card and in the listings' do
      documents = tenant.atua_transport_documents.where(id: document.id)
      net_freight = described_class.for(documents)

      expect(net_freight.employer_inss).to eq(Money.from_cents(21_678))
      expect(net_freight.net).to eq(Money.from_cents(529_235))
      expect(documents.with_freight_totals.first[:net_cents]).to eq(529_235)
    end
  end

  context 'with an Atua expense apportioned between a transport document of the trip and another one' do
    let!(:toll) { create(:atua_expense, tenant:, total_cents: 60_000, transport_document_codes: [1, 2]) }

    before do
      create(:atua_expense_allocation, expense: toll, transport_document: document, amount_cents: 40_000)
      create(:atua_expense_allocation, expense: toll, transport_document: voucher_document, amount_cents: 20_000)
    end

    it 'subtracts only the share of the transport documents of the trip' do
      net_freight = described_class.for(tenant.atua_transport_documents.where(id: document.id))

      expect(net_freight.expenses).to eq(Money.from_cents(85_000))
    end
  end

  context 'with the advance ICMS of a guide still pending' do
    let!(:advance_icms) { create(:freight_expense, :advance_icms, tenant:, transport_document: document) }

    it 'subtracts the provisioned ICMS from the net freight, the same way the net freight of the listings does' do
      net_freight = described_class.for(tenant.atua_transport_documents.where(id: document.id))

      expect(net_freight.advance_icms).to eq(Money.from_cents(120_000))
      expect(net_freight.net).to eq(Money.from_cents(430_913))
      expect(tenant.atua_transport_documents.with_freight_totals.find(document.id)[:net_cents]).to eq(430_913)
    end
  end

  context 'with the share of the third party driver freight of a Gerdau trip' do
    let!(:third_party_freight) do
      create(:freight_expense, :third_party_freight, tenant:, transport_document: document, base_cents: 390_000, amount_cents: 276_933)
    end

    it 'subtracts the share from the net freight, the same way the net freight of the listings does' do
      net_freight = described_class.for(tenant.atua_transport_documents.where(id: document.id))

      expect(net_freight.third_party_freight).to eq(Money.from_cents(276_933))
      expect(net_freight.net).to eq(Money.from_cents(273_980))
      expect(tenant.atua_transport_documents.with_freight_totals.find(document.id)[:net_cents]).to eq(273_980)
    end
  end

  context 'with value complements of the transport documents' do
    let!(:complement) do
      create(:atua_transport_document, tenant:, issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT, freight_cents: 45_000,
                                       complemented_transport_document: document)
    end

    it 'credits the complements to the original and does not change its gross freight' do
      net_freight = described_class.for(tenant.atua_transport_documents.where(id: document.id))

      expect(net_freight.freight).to eq(Money.from_cents(1_000_000))
      expect(net_freight.complement_credit).to eq(Money.from_cents(45_000))
      expect(net_freight.complement_transfer).to eq(Money.from_cents(0))
      expect(net_freight.net).to eq(Money.from_cents(595_913))
    end

    it 'transfers the value of the complement, leaving it without net freight' do
      net_freight = described_class.for(tenant.atua_transport_documents.where(id: complement.id))

      expect(net_freight.freight).to eq(Money.from_cents(45_000))
      expect(net_freight.complement_transfer).to eq(Money.from_cents(45_000))
      expect(net_freight.net).to eq(Money.from_cents(0))
    end

    it 'counts the complement once when both documents are listed' do
      net_freight = described_class.for(tenant.atua_transport_documents.where(id: [document.id, complement.id]))

      expect(net_freight.freight).to eq(Money.from_cents(1_045_000))
      expect(net_freight.net).to eq(Money.from_cents(595_913))
    end
  end
end
