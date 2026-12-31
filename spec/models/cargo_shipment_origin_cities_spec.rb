require 'rails_helper'

RSpec.describe CargoShipmentOriginCities do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:sabara) { create(:city, tenant:, name: 'Sabará', state: 'MG') }
  let!(:other_sabara) { create(:city, tenant: other_tenant, name: 'Sabará', state: 'MG') }
  let!(:customer) { create(:atua_customer, tenant:, code: 10, city: 'SABARA ', state: 'MG') }

  def suggestions
    described_class.new(tenant, tenant.atua_customers).by_customer_code
  end

  def create_documents(count, origin_city, **)
    create_list(:atua_transport_document, count, tenant:, taker_code: 10, origin_city:, origin_state: 'MG', **)
  end

  it 'suggests the city of a customer without CT-es, whatever the accents' do
    expect(suggestions).to eq(10 => sabara.id)
  end

  it 'suggests nothing when the city is deactivated, not registered or of another state' do
    create(:atua_customer, tenant:, code: 20, city: 'TAUBATE', state: 'SP')
    create(:atua_customer, tenant:, code: 30, city: 'SABARA', state: 'SP')
    create(:atua_customer, tenant:, code: 40, city: nil, state: nil)
    expect(suggestions.keys).to eq([10])

    sabara.update!(activated: false)
    expect(suggestions).to eq({})
  end

  context 'when 20% of the CT-es leave from the city of the customer' do
    let!(:documents) { create_documents(1, 'SABARA') + create_documents(4, 'CONFINS') }

    it 'suggests the city' do
      expect(suggestions).to eq(10 => sabara.id)
    end

    it 'stops suggesting it below that share' do
      create_documents(1, 'CONFINS')

      expect(suggestions).to eq({})
    end

    it 'ignores the CT-es of another tenant and the sales of vehicles' do
      create_list(:atua_transport_document, 3, tenant: other_tenant, taker_code: 10, origin_city: 'CONFINS', origin_state: 'MG')
      create_documents(3, 'CONFINS', vehicle_sale: true)

      expect(suggestions).to eq(10 => sabara.id)
    end
  end
end
