class CreateGalleryItems < ActiveRecord::Migration[8.1]
  def change
    create_table :gallery_items do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :folder, null: false, foreign_key: { to_table: :gallery_folders }
      t.references :uploaded_by, foreign_key: { to_table: :users }
      t.string :key, null: false, index: { unique: true }
      t.string :filename, null: false
      t.string :content_type, null: false
      t.bigint :byte_size, null: false

      t.timestamps
    end
  end
end
