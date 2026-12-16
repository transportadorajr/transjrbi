require 'rails_helper'
require Rails.root.join('db/migrate/20261216143929_add_integrations_resource')

RSpec.describe AddIntegrationsResource do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  before { Resource.where(slug: 'integrations').delete_all }

  it 'creates the writable integrations resource' do
    expect { migration.up }.to change(Resource, :count).by(1)

    expect(Resource.where(slug: 'integrations').pluck(:name, :writable)).to eq([['Integrações', true]])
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
