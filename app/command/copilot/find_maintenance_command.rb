module Copilot
  class FindMaintenanceCommand
    REPORT_TYPES = %i[manifests fleet_vehicles].freeze

    class << self
      def call(contact, plate: nil)
        new(contact, plate:).call
      end
    end

    def initialize(contact, plate: nil)
      @contact = contact
      @plate = plate.presence
    end

    def call
      return { status: missing_filter? ? :missing_filter : :not_found, last_synced_at: } if plates.empty?

      { status: :ok, last_synced_at:, vehicles: plates.map { |vehicle_plate| vehicle_attributes(vehicle_plate) } }
    end

    private

    attr_reader :contact, :plate

    def last_synced_at
      contact.tenant.last_synced_at_of(REPORT_TYPES)
    end

    def missing_filter?
      contact.profile_administrative? && plate.nil?
    end

    def plates
      @plates ||= ContactPlatesCommand.call(contact, plate:)
    end

    def orders
      contact.tenant.maintenance_orders.where(plate: plates)
    end

    def pending_orders
      @pending_orders ||= orders.pending.order(:opened_at, :id).group_by(&:plate)
    end

    def finished_orders
      @finished_orders ||= orders.finished.order(Arel.sql('COALESCE(finished_at, opened_at) DESC'), id: :desc).group_by(&:plate)
    end

    def odometers
      @odometers ||= Vehicles::CurrentOdometerCommand.call(contact.tenant, plates)
    end

    def vehicle_attributes(vehicle_plate)
      finished = finished_orders.fetch(vehicle_plate, [])

      {
        plate: vehicle_plate,
        pending_orders: pending_orders.fetch(vehicle_plate, []).map { |order| order_attributes(order) },
        last_finished_order: finished.first && order_attributes(finished.first),
        next_preventive: next_preventive(finished.find(&:next_preventive_km), odometers[vehicle_plate]),
      }
    end

    def order_attributes(order)
      {
        number: order.number,
        maintenance_type: order.maintenance_type_name,
        status: order.status_type_name,
        opened_at: order.opened_at,
        estimated_completion_at: order.estimated_completion_at,
        overdue: order.overdue?,
        finished_at: order.finished_at,
        reported_defect: order.reported_defect,
      }
    end

    def next_preventive(order, odometer)
      return if order.nil?

      {
        due_km: order.next_preventive_km,
        current_km: odometer&.current_km,
        remaining_km: odometer && (order.next_preventive_km - odometer.current_km),
        odometer_read_on: odometer&.read_on,
      }
    end
  end
end
