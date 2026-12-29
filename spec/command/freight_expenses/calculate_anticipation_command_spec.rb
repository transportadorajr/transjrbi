require 'rails_helper'

RSpec.describe FreightExpenses::CalculateAnticipationCommand do
  let(:tenant) { create(:tenant) }
  let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
  let(:issued_at) { Time.zone.local(2026, 10, 15, 10) }
  let(:nothing_changed) { described_class::Result.new(saved: 0, removed: 0) }
  let!(:rate) { create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 9, 1)) }
  let!(:document) do
    create(:atua_transport_document, tenant:, taker_code: 501, issued_at:, freight_cents: 1_000_000, icms_cents: 120_000,
                                     due_dates: [Date.new(2026, 11, 29)])
  end

  before { create(:atua_customer, tenant:, code: 501, customer_group: usiminas) }

  it 'discounts the rate once from the gross freight, whatever the due date' do
    without_due_date = create(:atua_transport_document, tenant:, taker_code: 501, issued_at:, freight_cents: 1_000_000, due_dates: [])

    expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 2, removed: 0))

    expect(FreightExpense.count).to eq(2)
    expect(FreightExpense.pluck(:transport_document_id)).to contain_exactly(document.id, without_due_date.id)
    expect(FreightExpense.all).to all(
      have_attributes(tenant:, kind_type: 'anticipation', anticipation_rate: rate, base_cents: 1_000_000,
                      anticipation_percentage: BigDecimal('1.23608'), amount_cents: 12_361, calculated_at: be_present),
    )
  end

  it 'can run again without changing the expenses' do
    described_class.call(tenant)

    expect { expect(described_class.call(tenant)).to eq(nothing_changed) }
      .not_to(change { FreightExpense.pluck(:id, :amount_cents, :updated_at) })
  end

  it 'uses the rate in force on the day of the issue' do
    december = create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 12, 1), percentage: BigDecimal('2'))
    last_of_november = create(:atua_transport_document, tenant:, taker_code: 501, issued_at: Time.zone.local(2026, 11, 30, 23, 30), freight_cents: 1_000_000)
    first_of_december = create(:atua_transport_document, tenant:, taker_code: 501, issued_at: Time.zone.local(2026, 12, 1, 0, 30), freight_cents: 1_000_000)

    described_class.call(tenant)

    expect(last_of_november.freight_expenses.sole).to have_attributes(anticipation_rate: rate, amount_cents: 12_361)
    expect(first_of_december.freight_expenses.sole).to have_attributes(anticipation_rate: december, amount_cents: 20_000)
  end

  it 'discounts nothing before the first validity' do
    rate.update!(valid_from: Date.new(2026, 11, 1))

    expect(described_class.call(tenant)).to eq(nothing_changed)
    expect(FreightExpense.count).to eq(0)
  end

  it 'stops the discount from a validity with a zero rate' do
    create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 10, 1), percentage: 0)

    expect(described_class.call(tenant)).to eq(nothing_changed)
  end

  it 'leaves out other customers, CEs, value complements and canceled transport documents' do
    create(:atua_customer, tenant:, code: 502, customer_group: create(:customer_group, tenant:, name: 'GERDAU'))
    create(:atua_transport_document, tenant:, taker_code: 502, issued_at:)
    create(:atua_transport_document, tenant:, taker_code: 501, issued_at:, document_kind: 'ce')
    create(:atua_transport_document, tenant:, taker_code: 501, issued_at:, issue_kind: 'Complemento de Valores')
    create(:atua_transport_document, tenant:, taker_code: 501, issued_at:, canceled_at: Time.current)

    described_class.call(tenant)

    expect(FreightExpense.pluck(:transport_document_id)).to eq([document.id])
  end

  it 'recalculates when the percentage changes and removes the expense of a canceled transport document' do
    described_class.call(tenant)
    rate.update!(percentage: BigDecimal('1.23609'))

    expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 1, removed: 0))

    document.update!(canceled_at: Time.current)

    expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 1))
    expect(FreightExpense.count).to eq(0)
  end

  it 'keeps the other expenses of the transport document' do
    commission = create(:freight_expense, tenant:, transport_document: document)

    described_class.call(tenant)

    expect(document.freight_expenses.pluck(:kind_type)).to contain_exactly('commission', 'anticipation')
    expect(commission.reload.amount_cents).to eq(2_000)
  end

  context 'with the rate of another tenant' do
    let(:other_tenant) { create(:tenant) }
    let!(:other_document) { create(:atua_transport_document, tenant: other_tenant, taker_code: 501, issued_at:) }

    before { create(:atua_customer, tenant: other_tenant, code: 501, customer_group: create(:customer_group, tenant: other_tenant, name: 'USIMINAS')) }

    it 'never discounts it from the transport documents of a tenant without a rate' do
      expect(described_class.call(other_tenant)).to eq(nothing_changed)
      described_class.call(tenant)

      expect(other_document.freight_expenses.count).to eq(0)
    end
  end
end
