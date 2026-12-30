class ClassifySteelCustomerGroupsByCity < ActiveRecord::Migration[8.1]
  GROUPS = %w[ARCELOR GERDAU USIMINAS].freeze

  def up
    CustomerGroup.reset_column_information
    CustomerGroup.where(name: GROUPS, classified_by_city_at: nil).update_all(classified_by_city_at: Time.current, updated_at: Time.current)
  end

  def down; end
end
