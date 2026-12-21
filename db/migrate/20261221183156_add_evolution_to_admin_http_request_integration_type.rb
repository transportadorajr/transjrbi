class AddEvolutionToAdminHttpRequestIntegrationType < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_enum_value :admin_http_request_integration_type, 'evolution', if_not_exists: true
  end

  def down
    execute <<~SQL.squish
      DELETE FROM admin_http_requests WHERE integration_type = 'evolution'
    SQL
  end
end
