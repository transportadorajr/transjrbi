require 'rails_helper'
require Rails.root.join('db/migrate/20261216143931_import_integration_credentials')

RSpec.describe ImportIntegrationCredentials do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenants) { create_list(:tenant, 2) }

  before { allow(Rails.application.credentials).to receive(:[]) { |key| { tomtom: { api_key: 'tomtom-key' } }[key] } }

  it 'copies the credentials to every tenant' do
    expect { migration.up }.to change(Tomtom::Account, :count).by(2)

    expect(Tomtom::Account.pluck(:tenant_id)).to match_array(tenants.map(&:id))
  end

  it 'can run again without duplicating the accounts' do
    migration.up

    expect { migration.up }.not_to change(Tomtom::Account, :count)
  end
end
