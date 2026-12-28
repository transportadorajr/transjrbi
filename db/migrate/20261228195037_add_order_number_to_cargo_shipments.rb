class AddOrderNumberToCargoShipments < ActiveRecord::Migration[8.1]
  def change
    add_column :cargo_shipments, :order_number, :string
  end
end
