require 'rails_helper'
require Rails.root.join('db/migrate/20261228172508_backfill_axles_and_body_type_of_cargo_shipments')

RSpec.describe BackfillAxlesAndBodyTypeOfCargoShipments do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenant) { create(:tenant) }
  let!(:city) { create(:city, tenant:) }

  def shipment_with(*types, **)
    create(:cargo_shipment, tenant:, origin_city: city, **).tap do |shipment|
      CargoShipment.where(id: shipment.id).update_all("vehicle_type = '{#{types.join(',')}}'")
    end
  end

  it 'converts every old vehicle type to axles and body types' do
    expected = {
      %w[rodotrem] => [[9], []], %w[fourth_axle_low_side] => [[7], %w[low_side]], %w[ls] => [[6], []], %w[sider] => [[], %w[sider]],
      %w[sider_low_side] => [[], %w[sider low_side]], %w[sider rodotrem] => [[9], %w[sider]], [] => [[], []]
    }
    shipments = expected.keys.index_with { |types| shipment_with(*types) }

    migration.up

    expect(shipments.transform_values { |shipment| shipment.reload.values_at(:axles, :body_type) }).to eq(expected)
  end

  it 'keeps the axles of a shipment already converted' do
    shipment = shipment_with('ls', axles: [5])

    migration.up

    expect(shipment.reload.axles).to eq([5])
  end
end
