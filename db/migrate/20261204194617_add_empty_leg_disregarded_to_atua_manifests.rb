class AddEmptyLegDisregardedToAtuaManifests < ActiveRecord::Migration[8.1]
  def change
    add_column :atua_manifests, :empty_leg_disregarded_at, :datetime
    add_reference :atua_manifests, :empty_leg_disregarded_by, foreign_key: { to_table: :users }
  end
end
