class CreateGalleryFolders < ActiveRecord::Migration[8.1]
  def change
    create_table :gallery_folders do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :parent, foreign_key: { to_table: :gallery_folders }
      t.references :owner, polymorphic: true, index: { unique: true }
      t.string :name, null: false
      t.string :path, null: false
      t.string :key

      t.timestamps
    end

    add_index :gallery_folders, %i[tenant_id parent_id name], unique: true, nulls_not_distinct: true
    add_index :gallery_folders, %i[tenant_id key], unique: true
  end
end
