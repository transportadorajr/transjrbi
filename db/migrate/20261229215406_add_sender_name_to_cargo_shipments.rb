class AddSenderNameToCargoShipments < ActiveRecord::Migration[8.1]
  def change
    add_column :cargo_shipments, :sender_name, :string
  end
end
