require 'rails_helper'
require Rails.root.join('db/migrate/20261228172518_add_cargo_shipment_freight_resource')

RSpec.describe AddCargoShipmentFreightResource do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  before { Resource.where(slug: 'cargo_shipment_freight').delete_all }

  it 'creates the writable resource of the freight values' do
    expect { migration.up }.to change(Resource, :count).by(1)

    expect(Resource.where(slug: 'cargo_shipment_freight').pluck(:name, :writable)).to eq([['Valores do frete da carga', true]])
  end

  it 'can run again without duplicating the resource' do
    migration.up

    expect { migration.up }.not_to change(Resource, :count)
  end

  it 'removes the resource on rollback when nobody has access to it' do
    migration.up

    expect { migration.down }.to change(Resource, :count).by(-1)
  end
end
