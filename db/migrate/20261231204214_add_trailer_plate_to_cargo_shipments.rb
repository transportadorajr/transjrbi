class AddTrailerPlateToCargoShipments < ActiveRecord::Migration[8.1]
  def change
    add_column :cargo_shipments, :trailer_plate, :string
  end
end
