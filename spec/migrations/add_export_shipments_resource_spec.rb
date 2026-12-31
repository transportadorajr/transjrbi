require 'rails_helper'
require Rails.root.join('db/migrate/20261231131214_add_export_shipments_resource')

RSpec.describe AddExportShipmentsResource do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  before { Resource.where(slug: 'export_shipments').delete_all }

  it 'creates the writable resource of the export shipments' do
    expect { migration.up }.to change(Resource, :count).by(1)

    expect(Resource.where(slug: 'export_shipments').pluck(:name, :writable)).to eq([['Cargas de exportação', true]])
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
