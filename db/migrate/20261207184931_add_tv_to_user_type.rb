class AddTvToUserType < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_enum_value :user_type, 'tv', if_not_exists: true
  end

  def down
    execute <<~SQL.squish
      UPDATE users SET user_type = 'operator' WHERE user_type = 'tv'
    SQL
  end
end
