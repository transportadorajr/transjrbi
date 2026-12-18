module Dashboard
  class ComponentChangeAlerts
    ATTENTION_KM = 5_000
    CRITICAL_KM = 1_000
    BANDS = %i[ok attention critical unregistered].freeze
    BAND_KINDS = { ok: :success, attention: :warning, critical: :danger, unregistered: :secondary }.freeze

    Row = Data.define(:vehicle, :component_type, :change, :odometer) do
      delegate :plate, to: :vehicle

      def current_km
        odometer&.current_km
      end

      def remaining_km
        change.next_change_km - current_km if change&.km_alert? && odometer
      end

      def overdue?
        remaining_km&.negative?
      end

      def band
        return :unregistered if remaining_km.nil?
        return :ok if remaining_km > ATTENTION_KM

        remaining_km >= CRITICAL_KM ? :attention : :critical
      end
    end

    class << self
      def bands
        BANDS.index_by { |band| I18n.t(band, scope: 'component_change_alerts.bands') }
      end
    end

    def initialize(tenant:, vehicles:, component_type: nil)
      @tenant = tenant
      @vehicles = vehicles.to_a.uniq(&:plate)
      @component_type = component_type.to_s.to_sym
    end

    def rows
      @rows ||= vehicles.flat_map { |vehicle| rows_of(vehicle) }
        .sort_by { |row| [row.remaining_km.nil? ? 1 : 0, row.remaining_km.to_i, row.plate, row.component_type] }
    end

    def with_band(band)
      return rows unless BANDS.include?(band.to_s.to_sym)

      rows.select { |row| row.band == band.to_sym }
    end

    def counts
      @counts ||= BANDS.index_with(0).merge(rows.map(&:band).tally)
    end

    private

    attr_reader :tenant, :vehicles, :component_type

    def rows_of(vehicle)
      components_for(vehicle).map do |component|
        Row.new(vehicle:, component_type: component, change: changes[[vehicle.plate, component.to_s]], odometer: odometers[vehicle.plate])
      end
    end

    def components_for(vehicle)
      components = VehicleComponentChange.components_for(vehicle)
      return components unless VehicleComponentChange::COMPONENTS.include?(component_type)

      components & [component_type]
    end

    def changes
      @changes ||= tenant.vehicle_component_changes.latest.where(plate: vehicles.map(&:plate)).index_by { |change| [change.plate, change.component_type] }
    end

    def odometers
      @odometers ||= Vehicles::CurrentOdometerCommand.call(tenant, vehicles.map(&:plate))
    end
  end
end
