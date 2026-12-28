class AddRequiresOrderNumberAtToCustomerGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :customer_groups, :requires_order_number_at, :datetime
  end
end
