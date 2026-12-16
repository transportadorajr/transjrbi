class ImportIntegrationCredentials < ActiveRecord::Migration[8.1]
  def up
    Tenant.find_each { |tenant| Integrations::ImportCredentialsCommand.call(tenant) }
  end

  def down; end
end
