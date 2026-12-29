class AddClassifiedByCityAtToCustomerGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :customer_groups, :classified_by_city_at, :datetime
  end
end
