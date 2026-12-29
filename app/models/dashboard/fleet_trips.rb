module Dashboard
  class FleetTrips
    Trip = Data.define(:driver_code, :driver_name, :employee, :plate, :truck_group, :destination_city, :destination_state, :macro_region,
                       :started_on, :position)

    def initialize(tenant:, date: Date.current)
      @tenant = tenant
      @date = date
    end

    def all
      @all ||= manifests.filter_map { |driver_code, manifest| trip_for(driver_code, manifest) if manifest.final_destination }
    end

    private

    attr_reader :tenant, :date

    def trip_for(driver_code, manifest)
      city, state = manifest.final_destination
      employee = employees_by_code[driver_code]
      document = route_document_for(manifest, driver_code)

      Trip.new(driver_code:, driver_name: employee&.display_name || document&.driver_name, employee:, plate: manifest.plate,
               truck_group: truck_group_for(manifest, document), destination_city: city, destination_state: state,
               macro_region: MacroRegion.for_origin(macro_regions, city, state), started_on: started_on(manifest),
               position: positions_by_plate[manifest.plate])
    end

    def manifests
      @manifests ||= WorkSchedules::CurrentTripsCommand.call(tenant, nil, date).except(*tenant.excluded_drivers.pluck(:code)).compact
    end

    def positions_by_plate
      @positions_by_plate ||= tenant.vehicle_positions.where(plate: manifests.values.filter_map(&:plate)).index_by(&:plate)
    end

    def employees_by_code
      @employees_by_code ||= tenant.employees.active_drivers.joins(:driver).where(drivers: { code: manifests.keys }).preload(:driver)
        .index_by(&:driver_code)
    end

    def macro_regions
      @macro_regions ||= tenant.macro_regions.activated.preload(:cities).to_a
    end

    def truck_groups
      @truck_groups ||= tenant.truck_groups.activated.preload(:plate_periods).order(:id).to_a
    end

    def route_document_for(manifest, driver_code)
      documents = manifest.route_documents.select(&:on_route?).filter_map(&:transport_document)

      documents.find { |document| document.driver_code == driver_code && document.axles } || documents.find(&:axles) || documents.first
    end

    def truck_group_for(manifest, document)
      return if document&.axles.nil?

      TruckGroup.for_document(truck_groups, plate: manifest.plate || document.plate, axles: document.axles, date:)
    end

    def started_on(manifest)
      manifest.trip_started_at&.to_date || manifest.departure_on || manifest.issued_on
    end
  end
end
