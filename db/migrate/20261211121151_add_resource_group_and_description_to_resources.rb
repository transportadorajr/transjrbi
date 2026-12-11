class AddResourceGroupAndDescriptionToResources < ActiveRecord::Migration[8.1]
  def change
    add_reference :resources, :resource_group, foreign_key: true
    add_column :resources, :description, :text
  end
end
