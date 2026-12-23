require 'rails_helper'
require Rails.root.join('db/migrate/20261223190052_add_copilot_metrics_resource')

RSpec.describe AddCopilotMetricsResource do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  before { Resource.where(slug: 'copilot_metrics').delete_all }

  it 'creates the read-only Copiloto metrics resource' do
    expect { migration.up }.to change(Resource, :count).by(1)

    expect(Resource.where(slug: 'copilot_metrics').pluck(:name, :writable)).to eq([['Métricas do Copiloto', false]])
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
