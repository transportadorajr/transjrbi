class CreateCargoShipmentVersions < ActiveRecord::Migration[8.1]
  def change
    create_table :cargo_shipment_versions do |t|
      t.references :tenant, null: false, foreign_key: { on_delete: :cascade }
      t.string :item_type, null: false
      t.bigint :item_id, null: false
      t.string :event, null: false
      t.bigint :whodunnit
      t.string :user_name
      t.jsonb :object_changes, null: false, default: {}
      t.jsonb :reference_names, null: false, default: {}

      t.datetime :created_at, null: false

      t.index %i[item_type item_id]
      t.index :whodunnit
      t.foreign_key :users, column: :whodunnit, on_delete: :nullify
    end
  end
end
