class AddGerensatToAdminHttpRequestIntegrationType < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_enum_value :admin_http_request_integration_type, 'gerensat', if_not_exists: true
  end

  def down
    execute "DELETE FROM admin_http_requests WHERE integration_type = 'gerensat'"
  end
end
