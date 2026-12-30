class AddInCargoShipmentsAtToEmployees < ActiveRecord::Migration[8.1]
  def change
    add_column :employees, :in_cargo_shipments_at, :datetime
  end
end
