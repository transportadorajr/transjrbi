class CreateResourceGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :resource_groups do |t|
      t.string :name, null: false

      t.timestamps
    end

    add_index :resource_groups, :name, unique: true
  end
end
