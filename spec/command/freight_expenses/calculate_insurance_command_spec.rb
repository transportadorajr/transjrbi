require 'rails_helper'

RSpec.describe FreightExpenses::CalculateInsuranceCommand do
  let(:tenant) { create(:tenant) }

  context 'without an insurance rate' do
    before { create(:atua_transport_document, tenant:, goods_value_cents: 838_998) }

    it 'does not record the insurance' do
      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 0))
      expect(FreightExpense.count).to eq(0)
    end
  end

  context 'with an insurance rate' do
    let!(:rate) { create(:insurance_rate, tenant:) }
    let!(:national) do
      create(:atua_transport_document, tenant:, number: '76001', goods_value_cents: 838_998, freight_cents: 55_504, destination_state: 'MG',
                                       issued_at: Time.zone.local(2026, 10, 5, 8))
    end
    let!(:international) do
      create(:atua_transport_document, tenant:, number: '76002', goods_value_cents: 838_998, freight_cents: 55_504, destination_state: 'ex',
                                       issued_at: Time.zone.local(2026, 10, 6, 8))
    end
    let!(:export) do
      create(:atua_transport_document, tenant:, number: '76011', goods_value_cents: 838_998, freight_cents: 55_504, destination_state: 'PR',
                                       cargo_destination_type: 'export', issued_at: Time.zone.local(2026, 10, 7, 8))
    end

    before do
      link_to_manifest(national)
      link_to_manifest(international)
      link_to_manifest(export)
      link_to_manifest(create(:atua_transport_document, tenant:, number: '76003', document_kind: 'ce', goods_value_cents: 100_000))
      link_to_manifest(create(:atua_transport_document, tenant:, number: '76012', document_kind: 'ce', cargo_destination_type: 'export',
                                                        destination_state: 'EX', goods_value_cents: 100_000))
      link_to_manifest(create(:atua_transport_document, tenant:, number: '76004', issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT,
                                                        goods_value_cents: 100_000))
      link_to_manifest(create(:atua_transport_document, tenant:, number: '76005', canceled_at: Time.current, goods_value_cents: 100_000))
      link_to_manifest(create(:atua_transport_document, tenant: create(:tenant), number: '76006', goods_value_cents: 100_000))
    end

    it 'records the insurance over the goods value, adding the international insurance and its IOF on the export cargo' do
      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 3, removed: 0))

      expect(FreightExpense.count).to eq(3)
      expect(FreightExpense.order(:transport_document_id).map { |expense| expense_values(expense) }).to eq(
        [
          ['76001', rate, 838_998, BigDecimal('0.022'), nil, 0, BigDecimal('0'), 0, 185],
          ['76002', rate, 838_998, BigDecimal('0.022'), BigDecimal('0.065'), 545, BigDecimal('7.38'), 40, 770],
          ['76011', rate, 838_998, BigDecimal('0.022'), BigDecimal('0.065'), 545, BigDecimal('7.38'), 40, 770],
        ],
      )
      expect(FreightExpense.all).to all(have_attributes(tenant:, kind_type: 'insurance', commission_rule: nil, calculated_at: be_present))
    end

    it 'can run again without changing the insurance' do
      described_class.call(tenant)

      expect { expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 0)) }
        .not_to(change { FreightExpense.order(:id).pluck(:id, :amount_cents, :updated_at) })
    end

    it 'keeps the other expenses of the same transport document' do
      commission = create(:freight_expense, tenant:, transport_document: national)

      described_class.call(tenant)

      expect(commission.reload).to be_commission
      expect(national.freight_expenses.pluck(:kind_type)).to contain_exactly('commission', 'insurance')
    end

    it 'recalculates the insurance of every transport document when the rate is changed' do
      described_class.call(tenant)
      rate.update!(insurance_percentage: BigDecimal('0.03'))

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 3, removed: 0))
      expect(FreightExpense.find_by!(transport_document: national)).to have_attributes(percentage: BigDecimal('0.03'), amount_cents: 252)
      expect(FreightExpense.find_by!(transport_document: export)).to have_attributes(percentage: BigDecimal('0.03'), iof_cents: 40,
                                                                                     amount_cents: 837)
    end

    it 'recalculates the international insurance and its IOF when the international rate is changed' do
      described_class.call(tenant)
      rate.update!(international_insurance_percentage: BigDecimal('0.07'), iof_percentage: BigDecimal('6.38'))

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 2, removed: 0))
      expect(FreightExpense.find_by!(transport_document: national)).to have_attributes(international_insurance_cents: 0, amount_cents: 185)
      expect(FreightExpense.find_by!(transport_document: export)).to have_attributes(
        international_percentage: BigDecimal('0.07'), international_insurance_cents: 587, iof_cents: 37, amount_cents: 809,
      )
    end

    context 'when the rate has an IOF over the national insurance' do
      before { rate.update!(national_iof_percentage: BigDecimal('7.38')) }

      it 'adds the IOF over the national insurance' do
        described_class.call(tenant)

        expect(FreightExpense.find_by!(transport_document: national)).to have_attributes(
          national_iof_percentage: BigDecimal('7.38'), national_iof_cents: 14, international_insurance_cents: 0, iof_cents: 0, amount_cents: 199,
        )
        expect(FreightExpense.find_by!(transport_document: export)).to have_attributes(
          national_iof_percentage: BigDecimal('7.38'), national_iof_cents: 14, international_insurance_cents: 545, iof_cents: 40, amount_cents: 784,
        )
      end
    end

    it 'recalculates the insurance when the national IOF is changed' do
      described_class.call(tenant)
      rate.update!(national_iof_percentage: BigDecimal('7.38'))

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 3, removed: 0))
      expect(FreightExpense.find_by!(transport_document: national)).to have_attributes(national_iof_cents: 14, amount_cents: 199)
    end

    it 'removes the insurance of a transport document canceled afterwards' do
      described_class.call(tenant)
      international.update!(canceled_at: Time.current)

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 1))
      expect(FreightExpense.exists?(transport_document: international)).to be(false)
    end

    context 'with a transport document without a manifest' do
      let!(:without_manifest) { create(:atua_transport_document, tenant:, number: '76007', goods_value_cents: 100_000) }

      it 'does not record the insurance' do
        expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 3, removed: 0))
        expect(FreightExpense.exists?(transport_document: without_manifest)).to be(false)
      end

      it 'records the insurance once the transport document is linked to a manifest' do
        described_class.call(tenant)
        link_to_manifest(without_manifest)

        expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 1, removed: 0))
        expect(FreightExpense.exists?(transport_document: without_manifest)).to be(true)
      end
    end

    context 'with a transport document linked only to a canceled manifest' do
      let!(:on_canceled_manifest) { create(:atua_transport_document, tenant:, number: '76008', goods_value_cents: 100_000) }

      before { link_to_manifest(on_canceled_manifest, status: Atua::Manifest::CANCELED_STATUS) }

      it 'does not record the insurance' do
        described_class.call(tenant)

        expect(FreightExpense.exists?(transport_document: on_canceled_manifest)).to be(false)
      end
    end

    context 'with a transport document linked to a manifest removed from Atua' do
      let!(:on_removed_manifest) { create(:atua_transport_document, tenant:, number: '76009', goods_value_cents: 100_000) }

      before { link_to_manifest(on_removed_manifest, removed_from_atua_at: Time.current) }

      it 'does not record the insurance' do
        described_class.call(tenant)

        expect(FreightExpense.exists?(transport_document: on_removed_manifest)).to be(false)
      end
    end

    it 'removes the insurance of a transport document whose manifest is canceled afterwards' do
      manifest = link_to_manifest(create(:atua_transport_document, tenant:, number: '76010', goods_value_cents: 100_000))
      described_class.call(tenant)
      manifest.update!(status: Atua::Manifest::CANCELED_STATUS)

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 1))
    end
  end

  context 'with rates of several validities' do
    let!(:october) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1)) }
    let!(:before_october) { create_document('78001', Time.zone.local(2026, 9, 20, 8)) }
    let!(:in_november) { create_document('78002', Time.zone.local(2026, 11, 30, 23, 30)) }
    let!(:in_december) { create_document('78003', Time.zone.local(2026, 12, 1, 0, 15)) }

    before { described_class.call(tenant) }

    it 'keeps the insurance of the transport documents issued before a new validity' do
      december = create(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 1), insurance_percentage: BigDecimal('0.03'))

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 1, removed: 0))
      expect([before_october, in_november, in_december].map { |document| insurance_of(document) }).to eq(
        [[october, BigDecimal('0.022'), 185], [october, BigDecimal('0.022'), 185], [december, BigDecimal('0.03'), 252]],
      )
    end

    it 'uses the first rate for the transport documents issued before every validity' do
      expect(insurance_of(before_october)).to eq([october, BigDecimal('0.022'), 185])
    end

    it 'moves the transport documents back to the previous rate once a later one is removed' do
      december = create(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 1), insurance_percentage: BigDecimal('0.03'))
      described_class.call(tenant)
      december.destroy!

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 1, removed: 0))
      expect(insurance_of(in_december)).to eq([october, BigDecimal('0.022'), 185])
    end

    def create_document(number, issued_at)
      document = create(:atua_transport_document, tenant:, number:, goods_value_cents: 838_998, destination_state: 'MG', issued_at:)
      link_to_manifest(document)
      document
    end

    def insurance_of(document)
      expense = FreightExpense.insurance.find_by!(transport_document: document)
      [expense.insurance_rate, expense.percentage, expense.amount_cents]
    end
  end

  def link_to_manifest(document, **manifest_attributes)
    manifest = create(:atua_manifest, tenant: document.tenant, **manifest_attributes)
    create(:atua_transport_document_manifest, tenant: document.tenant, transport_document_code: document.code,
                                              manifest_number: manifest.number, branch_name: manifest.branch_name)
    manifest
  end

  def expense_values(expense)
    [expense.transport_document.number, expense.insurance_rate, expense.base_cents, expense.percentage, expense.international_percentage,
     expense.international_insurance_cents, expense.iof_percentage, expense.iof_cents, expense.amount_cents]
  end
end
