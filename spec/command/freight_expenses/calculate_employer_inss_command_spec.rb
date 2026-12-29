require 'rails_helper'

RSpec.describe FreightExpenses::CalculateEmployerInssCommand do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant) }
  let(:nothing_changed) { described_class::Result.new(saved: 0, removed: 0) }
  let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
  let!(:document) { create_document(number: '76197', value: 216.78) }

  def create_document(number:, value:, tenant: self.tenant, plate: 'MAM5101', taker_code: 6678, **attributes)
    create(:atua_transport_document, tenant:, number:, plate:, taker_code:, raw_data: { 'vl_inss_patronal' => value }, **attributes)
  end

  before do
    create(:own_fleet, tenant:, plates: %w[NLP6A36])
    create(:atua_customer, tenant:, code: 6678, customer_group: gerdau)
  end

  it 'saves the employer INSS Atua informs for the CT-e of a third party truck' do
    expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 1, removed: 0))

    expect(FreightExpense.count).to eq(1)
    expect(document.freight_expenses.sole).to have_attributes(tenant:, kind_type: 'employer_inss', base_cents: 21_678, amount_cents: 21_678,
                                                              calculated_at: be_present)
  end

  it 'ignores the INSS and the SEST/SENAT withheld from the driver, already inside the freight paid' do
    document.update!(raw_data: { 'vl_inss_patronal' => 24.6, 'vl_inss_retido' => 209.0, 'vl_sest_senat' => 47.5 })

    described_class.call(tenant)

    expect(document.freight_expenses.sole.amount_cents).to eq(2_460)
  end

  it 'can run again without changing the expenses' do
    described_class.call(tenant)

    expect { expect(described_class.call(tenant)).to eq(nothing_changed) }
      .not_to(change { FreightExpense.pluck(:id, :amount_cents, :updated_at) })
  end

  it 'leaves out the CT-es without employer INSS, of the own fleet, of other customers and canceled' do
    create(:atua_customer, tenant:, code: 477, customer_group: create(:customer_group, tenant:, name: 'ALAMEDA'))
    create_document(number: '76001', value: 0.0)
    create_document(number: '76002', value: nil)
    create(:atua_transport_document, tenant:, number: '76003', plate: 'MAM5101', taker_code: 6678)
    create_document(number: '76004', value: 50.0, plate: 'NLP6A36')
    create_document(number: '76005', value: 50.0, taker_code: 477)
    create_document(number: '76006', value: 50.0, canceled_at: Time.current)

    described_class.call(tenant)

    expect(FreightExpense.pluck(:transport_document_id)).to eq([document.id])
  end

  it 'follows the value of Atua and removes the expense of a canceled CT-e' do
    described_class.call(tenant)
    document.update!(raw_data: { 'vl_inss_patronal' => 100 })

    expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 1, removed: 0))
    expect(document.freight_expenses.sole.amount_cents).to eq(10_000)

    document.update!(canceled_at: Time.current)

    expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 1))
    expect(FreightExpense.count).to eq(0)
  end

  it 'never touches the CT-es of another tenant' do
    create(:own_fleet, tenant: other_tenant, plates: %w[NLP6A36])
    create(:atua_customer, tenant: other_tenant, code: 6678, customer_group: create(:customer_group, tenant: other_tenant, name: 'GERDAU'))
    other_document = create_document(number: '76197', value: 90.0, tenant: other_tenant)

    described_class.call(tenant)

    expect(other_document.freight_expenses.count).to eq(0)
  end
end
