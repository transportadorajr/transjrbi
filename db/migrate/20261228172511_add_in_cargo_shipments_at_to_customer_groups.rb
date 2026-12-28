class AddInCargoShipmentsAtToCustomerGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :customer_groups, :in_cargo_shipments_at, :datetime
  end
end
