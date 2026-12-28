require 'rails_helper'
require Rails.root.join('db/migrate/20261228172513_mark_cargo_shipment_customer_groups')

RSpec.describe MarkCargoShipmentCustomerGroups do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  context 'with the groups of the main cargo takers' do
    let!(:tenant) { create(:tenant) }
    let!(:marked_at) { Time.zone.local(2026, 11, 1, 8) }
    let!(:rio_azul) { create(:customer_group, tenant:, name: 'RIO AZUL') }
    let!(:indemil) { create(:customer_group, tenant:, name: 'INDEMIL') }
    let!(:marked) { create(:customer_group, tenant:, name: 'GERDAU', in_cargo_shipments_at: marked_at) }

    it 'marks only them and keeps the date of a group already marked' do
      migration.up

      expect(rio_azul.reload).to be_in_cargo_shipments
      expect(indemil.reload).not_to be_in_cargo_shipments
      expect(marked.reload.in_cargo_shipments_at).to eq(marked_at)
    end
  end
end
