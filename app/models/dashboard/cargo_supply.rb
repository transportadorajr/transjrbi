module Dashboard
  class CargoSupply
    KINDS = %i[arriving available].freeze

    Row = Data.define(:kind, :driver_code, :driver_name, :employee, :plate, :truck_group, :destination_city, :destination_state, :macro_region,
                      :trip_started_on, :shipment, :estimate) do
      def forwardable?
        employee.present? && shipment.nil?
      end

      def arriving?
        kind == :arriving
      end

      def estimated_arrival_at
        estimate&.estimated_arrival_at
      end
    end

    attr_reader :date

    def initialize(tenant:, macro_region_id: nil, date: Date.current, estimates: nil)
      @tenant = tenant
      @macro_region_id = macro_region_id.presence
      @date = date
      @estimates = estimates
    end

    def region_ids
      @region_ids ||= macro_region_id ? [macro_region_id.to_i] : base_region_ids
    end

    def rows
      @rows ||= arriving_rows.sort_by { |row| arrival_order(row) } +
        available_rows.sort_by { |row| row.driver_name.to_s }
    end

    def row_for(employee)
      rows.find { |row| row.employee == employee }
    end

    def to_allocate_count
      rows.count { |row| row.shipment.nil? }
    end

    def compatible_shipments(row)
      shipments = tenant.cargo_shipments.open.loading_from(date.iso8601).preload(:origin_city, :truck_group).order(:loading_on, :id)
      shipments = shipments.where(truck_group_id: [nil, row.truck_group.id]) if row.truck_group
      regions = row.macro_region ? [row.macro_region.id] : region_ids
      regions.any? ? shipments.where(origin_city: tenant.cities.where(macro_region_id: regions)) : shipments
    end

    private

    attr_reader :tenant, :macro_region_id

    def base_region_ids
      tenant.cities.activated.base.where.not(macro_region_id: nil).distinct.pluck(:macro_region_id)
    end

    def arriving_rows
      @arriving_rows ||= trips.filter_map do |driver_code, manifest|
        city, state = manifest.final_destination
        next if city.nil?

        region = MacroRegion.for_origin(macro_regions, city, state)
        next if region_ids.any? && region_ids.exclude?(region&.id)

        employee = employees_by_code[driver_code]
        document = route_document_for(manifest, driver_code)

        Row.new(kind: :arriving, driver_code:, driver_name: employee_name(employee) || document&.driver_name, employee:,
                plate: manifest.plate, truck_group: truck_group_for(manifest, document), destination_city: city, destination_state: state,
                macro_region: region, trip_started_on: trip_start(manifest), shipment: shipments_by_employee[employee&.id],
                estimate: estimate_for(manifest.plate))
      end
    end

    def available_rows
      availability = DriverAvailability.new(tenant:, date: date.iso8601)
      arriving_ids = arriving_rows.filter_map { |row| row.employee&.id }

      availability.rows(availability.employees.where.not(id: arriving_ids)).select { |row| row.status == :available }.map do |row|
        Row.new(kind: :available, driver_code: row.employee.driver_code, driver_name: employee_name(row.employee), employee: row.employee,
                plate: nil, truck_group: nil, destination_city: nil, destination_state: nil, macro_region: nil, trip_started_on: nil,
                shipment: shipments_by_employee[row.employee.id], estimate: nil)
      end
    end

    def arrival_order(row)
      [row.estimated_arrival_at ? 0 : 1, row.estimated_arrival_at || Time.zone.at(0), row.trip_started_on || date, row.driver_name.to_s]
    end

    def estimate_for(plate)
      return if plate.blank?

      @estimates ||= Gerensat::TripEstimatesCommand.call
      @estimates[Atua::TransportDocument.normalize_plate(plate)]
    end

    def trips
      @trips ||= WorkSchedules::CurrentTripsCommand.call(tenant, nil, date).except(*tenant.excluded_drivers.pluck(:code)).compact
    end

    def employees_by_code
      @employees_by_code ||= tenant.employees.active_drivers.joins(:driver).where(drivers: { code: trips.keys }).preload(:driver)
        .index_by(&:driver_code)
    end

    def shipments_by_employee
      @shipments_by_employee ||= tenant.cargo_shipments.not_canceled.where.not(employee_id: nil).loading_from(date.iso8601)
        .order(:loading_on, :id).group_by(&:employee_id).transform_values(&:first)
    end

    def macro_regions
      @macro_regions ||= tenant.macro_regions.activated.preload(:cities).to_a
    end

    def truck_groups
      @truck_groups ||= tenant.truck_groups.activated.order(:id).to_a
    end

    def route_document_for(manifest, driver_code)
      documents = manifest.route_documents.select(&:on_route?).filter_map(&:transport_document)

      documents.find { |document| document.driver_code == driver_code && document.axles } || documents.find(&:axles) || documents.first
    end

    def truck_group_for(manifest, document)
      return if document&.axles.nil?

      TruckGroup.for_document(truck_groups, plate: manifest.plate || document.plate, axles: document.axles)
    end

    def trip_start(manifest)
      manifest.trip_started_at&.to_date || manifest.departure_on || manifest.issued_on
    end

    def employee_name(employee)
      employee && (employee.nickname.presence || employee.name)
    end
  end
end
