class RequireOrderNumberOfIndemilCustomerGroup < ActiveRecord::Migration[8.1]
  GROUP = 'INDEMIL'.freeze
  FLAGS = %i[in_cargo_shipments_at requires_order_number_at].freeze

  def up
    CustomerGroup.reset_column_information
    FLAGS.each do |flag|
      CustomerGroup.where(name: GROUP, flag => nil).update_all(flag => Time.current, updated_at: Time.current)
    end
  end

  def down; end
end
