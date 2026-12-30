class AddReasonsToCargoShipmentChangeReasonType < ActiveRecord::Migration[8.1]
  def change
    %w[board_request driver_request logistics_adjustment mechanical_problem previous_unloading_delay appointment_change
       scheduling_error].each do |reason|
      add_enum_value :cargo_shipment_change_reason_type, reason, before: 'other', if_not_exists: true
    end
  end
end
