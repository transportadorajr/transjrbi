class MarkCargoShipmentCustomerGroups < ActiveRecord::Migration[8.1]
  GROUPS = ['VIRGINIA', 'ALAMEDA', 'UNIDAS', 'USIMINAS', 'ARCELOR', 'GERDAU', 'RIO AZUL'].freeze

  def up
    CustomerGroup.reset_column_information
    CustomerGroup.where(name: GROUPS, in_cargo_shipments_at: nil).update_all(in_cargo_shipments_at: Time.current, updated_at: Time.current)
  end

  def down; end
end
