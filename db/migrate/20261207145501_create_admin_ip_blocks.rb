class CreateAdminIpBlocks < ActiveRecord::Migration[8.1]
  def change
    create_table :admin_ip_blocks do |t|
      t.cidr :ip_range, null: false
      t.inet :last_ip, null: false
      t.integer :requests_count, null: false, default: 0
      t.integer :blocks_count, null: false, default: 1
      t.datetime :blocked_until, null: false
      t.datetime :unblocked_at

      t.timestamps
    end

    add_index :admin_ip_blocks, :ip_range, unique: true
    add_index :admin_ip_blocks, :blocked_until
  end
end
