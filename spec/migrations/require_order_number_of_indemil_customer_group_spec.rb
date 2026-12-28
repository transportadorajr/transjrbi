require 'rails_helper'
require Rails.root.join('db/migrate/20261228195041_require_order_number_of_indemil_customer_group')

RSpec.describe RequireOrderNumberOfIndemilCustomerGroup do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  context 'with the Indemil group and another one' do
    let!(:tenant) { create(:tenant) }
    let!(:indemil) { create(:customer_group, tenant:, name: 'INDEMIL') }
    let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }

    it 'lists the Indemil in the cargo shipments and requires its order number' do
      migration.up

      expect(indemil.reload).to be_in_cargo_shipments.and be_requires_order_number
      expect(gerdau.reload).not_to be_in_cargo_shipments
      expect(gerdau).not_to be_requires_order_number
    end
  end

  context 'when the Indemil group is already listed' do
    let!(:listed_at) { Time.zone.local(2026, 12, 1, 8) }
    let!(:indemil) { create(:customer_group, name: 'INDEMIL', in_cargo_shipments_at: listed_at) }

    it 'keeps the date it was listed' do
      migration.up

      expect(indemil.reload.in_cargo_shipments_at).to eq(listed_at)
      expect(indemil).to be_requires_order_number
    end
  end
end
