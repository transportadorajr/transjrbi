class CargoShipmentCancellationForm < BaseForm
  include CargoShipmentChangeReason

  attr_accessor :cargo_shipment

  def change_reason_required?
    !cargo_shipment.canceled?
  end

  def submit
    return if cargo_shipment.validate_cancel(**change_reason)

    errors.merge!(cargo_shipment.errors)
  end
end
