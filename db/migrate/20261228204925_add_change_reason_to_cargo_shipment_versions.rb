class AddChangeReasonToCargoShipmentVersions < ActiveRecord::Migration[8.1]
  def change
    create_enum :cargo_shipment_change_reason_type, %w[customer_request no_vehicle other]

    change_table :cargo_shipment_versions, bulk: true do |t|
      t.enum :change_reason_type, enum_type: :cargo_shipment_change_reason_type
      t.string :change_reason_note
    end
  end
end
