require 'rails_helper'

RSpec.describe CargoShipmentCustomerOptions do
  def options(**)
    described_class.new(tenant.atua_customers, **).rows.map { |option| [option.code, option.label] }
  end

  context 'with a group classified by city and another one by CNPJ' do
    let!(:tenant) { create(:tenant) }
    let!(:arcelor) { create(:customer_group, tenant:, name: 'ARCELOR', classified_by_city_at: Time.current) }
    let!(:virginia) { create(:customer_group, tenant:, name: 'VIRGINIA') }
    let!(:sabara) { create(:atua_customer, tenant:, code: 10, name: 'ARCELORMITTAL', city: 'SABARA', state: 'MG', customer_group: arcelor) }
    let!(:resende) { create(:atua_customer, tenant:, code: 20, name: 'ARCELORMITTAL', city: 'RESENDE', state: 'RJ', customer_group: arcelor) }
    let!(:other_resende) { create(:atua_customer, tenant:, code: 30, name: 'ARCELORMITTAL', city: 'Resende ', state: 'RJ', customer_group: arcelor) }
    let!(:without_city) do
      create(:atua_customer, tenant:, code: 40, name: 'ARCELORMITTAL', city: nil, document: '17.469.701/0001-77', customer_group: arcelor)
    end
    let!(:foods) do
      create(:atua_customer, tenant:, code: 50, name: 'VIRGINIA', city: 'SABARA', state: 'MG', document: '12.345.678/0001-90', customer_group: virginia)
    end

    it 'offers one option for each city and the others by the CNPJ, in alphabetical order' do
      expect(options).to eq(
        [
          [20, 'ARCELOR - RESENDE/RJ'],
          [10, 'ARCELOR - SABARA/MG'],
          [40, 'ARCELORMITTAL - 17.469.701/0001-77'],
          [50, 'VIRGINIA - 12.345.678/0001-90'],
        ],
      )
    end

    it 'keeps the selected branch as the option of its city' do
      expect(options(selected_code: 30)).to include([30, 'ARCELOR - RESENDE/RJ'])
      expect(options(selected_code: 30).map(&:first)).not_to include(20)
    end

    context 'when the branches of a city have CT-es' do
      let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
      let!(:document) { create(:atua_transport_document, tenant:, taker_code: 20) }
      let!(:other_documents) { create_list(:atua_transport_document, 2, tenant:, taker_code: 30) }
      let!(:stranger_documents) { create_list(:atua_transport_document, 3, tenant: other_tenant, taker_code: 20) }

      it 'chooses the branch with more CT-es in the tenant' do
        expect(options.map(&:first)).to eq([30, 10, 40, 50])
      end
    end
  end
end
