require 'rails_helper'
require Rails.root.join('db/migrate/20261222011005_add_copilot_connection_resource')

RSpec.describe AddCopilotConnectionResource do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  before { Resource.where(slug: 'copilot_connection').delete_all }

  it 'creates the writable Copiloto connection resource' do
    expect { migration.up }.to change(Resource, :count).by(1)

    expect(Resource.where(slug: 'copilot_connection').pluck(:name, :writable)).to eq([['Conexão do Copiloto', true]])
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
