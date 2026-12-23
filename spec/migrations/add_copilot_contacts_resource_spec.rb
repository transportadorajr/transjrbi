require 'rails_helper'
require Rails.root.join('db/migrate/20261223141014_add_copilot_contacts_resource')

RSpec.describe AddCopilotContactsResource do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  before { Resource.where(slug: 'copilot_contacts').delete_all }

  it 'creates the writable Copiloto contacts resource' do
    expect { migration.up }.to change(Resource, :count).by(1)

    expect(Resource.where(slug: 'copilot_contacts').pluck(:name, :writable)).to eq([['Contatos do Copiloto', true]])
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
