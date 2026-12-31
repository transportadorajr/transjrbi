require 'rails_helper'

RSpec.describe CargoShipmentOriginCity do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:sabara) { create(:city, tenant:, name: 'Sabará', state: 'MG') }
  let!(:other_sabara) { create(:city, tenant: other_tenant, name: 'Sabará', state: 'MG') }
  let!(:customer) { create(:atua_customer, tenant:, code: 10, city: 'SABARA ', state: 'MG') }

  def suggestion_for(customer)
    described_class.new(tenant, customer).suggestion
  end

  def create_documents(count, origin_city, **)
    create_list(:atua_transport_document, count, tenant:, taker_code: 10, origin_city:, origin_state: 'MG', **)
  end

  it 'suggests the city of a customer without CT-es, whatever the accents' do
    expect(suggestion_for(customer)).to eq(sabara)
  end

  it 'suggests nothing without a customer' do
    expect(suggestion_for(nil)).to be_nil
  end

  context 'when the city of the customer is deactivated' do
    before { sabara.update!(activated: false) }

    it 'suggests nothing' do
      expect(suggestion_for(customer)).to be_nil
    end
  end

  context 'when the city of the customer is not registered, is of another state or is blank' do
    let!(:unregistered) { create(:atua_customer, tenant:, code: 20, city: 'TAUBATE', state: 'SP') }
    let!(:other_state) { create(:atua_customer, tenant:, code: 30, city: 'SABARA', state: 'SP') }
    let!(:without_city) { create(:atua_customer, tenant:, code: 40, city: nil, state: nil) }

    it 'suggests nothing for those customers' do
      expect([unregistered, other_state, without_city].map { |customer| suggestion_for(customer) }).to all(be_nil)
    end
  end

  context 'when 20% of the CT-es leave from the city of the customer' do
    let!(:documents) { create_documents(1, 'SABARA') + create_documents(4, 'CONFINS') }

    it 'suggests the city' do
      expect(suggestion_for(customer)).to eq(sabara)
    end

    context 'with CT-es of another tenant and sales of vehicles from other cities' do
      let!(:stranger_documents) do
        create_list(:atua_transport_document, 3, tenant: other_tenant, taker_code: 10, origin_city: 'CONFINS', origin_state: 'MG')
      end
      let!(:vehicle_sales) { create_documents(3, 'CONFINS', vehicle_sale: true) }

      it 'ignores them' do
        expect(suggestion_for(customer)).to eq(sabara)
      end
    end
  end

  context 'when less than 20% of the CT-es leave from the city of the customer' do
    let!(:documents) { create_documents(1, 'SABARA') + create_documents(5, 'CONFINS') }

    it 'suggests nothing' do
      expect(suggestion_for(customer)).to be_nil
    end
  end
end
