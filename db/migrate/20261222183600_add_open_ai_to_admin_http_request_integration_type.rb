class AddOpenAiToAdminHttpRequestIntegrationType < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_enum_value :admin_http_request_integration_type, 'open_ai', if_not_exists: true
  end

  def down
    execute <<~SQL.squish
      DELETE FROM admin_http_requests WHERE integration_type = 'open_ai'
    SQL
  end
end
