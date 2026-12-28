require 'rails_helper'

RSpec.describe CargoShipmentVersion do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:, name: 'Bruna Dona') }
  let!(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let!(:customer) { create(:atua_customer, tenant:, code: 7101, document: '12.345.678/0001-90', document_digits: '12345678000190') }
  let!(:driver) { create(:employee, tenant:, name: 'JOSÉ DA SILVA') }

  context 'when a signed-in user creates a shipment' do
    let!(:shipment) do
      PaperTrail.request(whodunnit: user.id) { create(:cargo_shipment, tenant:, origin_city: maringa, customer:, employee: driver) }
    end
    let(:version) { described_class.sole }

    it 'records the user, the tenant and the names of the references' do
      expect(version).to have_attributes(tenant:, item: shipment, user:, user_name: 'Bruna Dona', event: 'create')
      expect(version.reference_name('origin_city_id', maringa.id)).to eq('Maringá - PR')
      expect(version.reference_name('customer_code', 7101)).to eq('12.345.678/0001-90')
      expect(version.reference_name('employee_id', driver.id)).to eq('JOSÉ DA SILVA')
      expect(version.reference_name('negotiator_id', driver.id)).to be_nil
    end

    it 'keeps the name of the user after the user is removed' do
      user.destroy!

      expect(version.reload).to have_attributes(whodunnit: nil, user_name: 'Bruna Dona')
    end
  end

  context 'when the change has no user' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }

    it 'is recorded without a name' do
      expect(described_class.sole).to have_attributes(user: nil, user_name: nil)
    end
  end
end
