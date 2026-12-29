class MarkCargoShipmentEmployees < ActiveRecord::Migration[8.1]
  NAMES = [
    'JORGE ZENOLDO SANTOS KOVALESKI',
    'BARBARA VICTORIA CORREIA',
    'DANIELLE CRISTINE SAMPAIO VIEI',
    'JAQUELINE APARECIDA BARBOSA',
  ].freeze

  def up
    Employee.reset_column_information
    Employee.where(in_cargo_shipments_at: nil).where(Employee.arel_table[:name].matches_any(NAMES.map { |name| "#{name}%" }))
      .update_all(in_cargo_shipments_at: Time.current, updated_at: Time.current)
  end

  def down; end
end
