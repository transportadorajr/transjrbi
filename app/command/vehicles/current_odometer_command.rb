module Vehicles
  class CurrentOdometerCommand
    Odometer = Data.define(:reading_km, :read_on, :driven_km) do
      def current_km
        reading_km + driven_km
      end
    end

    class << self
      def call(tenant, plates)
        new(tenant, plates).call
      end
    end

    def initialize(tenant, plates)
      @tenant = tenant
      @plates = plates.compact_blank.uniq
    end

    def call
      return {} if readings.empty?

      readings.to_h do |plate, (read_on, reading_km)|
        [plate, Odometer.new(reading_km:, read_on:, driven_km: driven_km(plate, read_on))]
      end
    end

    private

    attr_reader :tenant, :plates

    def readings
      @readings ||= (change_readings + order_readings).group_by(&:first)
        .transform_values { |rows| rows.map { |row| row.drop(1) }.max_by { |read_on, km| [read_on, km] } }
    end

    def change_readings
      tenant.vehicle_component_changes.where(plate: plates).group(:plate, :changed_on).maximum(:odometer_km)
        .map { |(plate, read_on), km| [plate, read_on, km] }
    end

    def order_readings
      tenant.maintenance_orders.where(plate: plates).where.not(odometer_km: nil).where.not(status_type: :cancelled)
        .pluck(:plate, :opened_at, :odometer_km).map { |plate, opened_at, km| [plate, opened_at.to_date, km] }
    end

    def driven_km(plate, read_on)
      trips.fetch(plate, []).sum(BigDecimal('0')) { |trip_on, km| trip_on > read_on ? km : 0 }.round.to_i
    end

    def trips
      @trips ||= Atua::Manifest.trips.where(tenant:, plate: readings.keys)
        .where(Arel.sql("#{Atua::Manifest.trip_on_sql} > ?", readings.values.map(&:first).min))
        .pluck(:plate, Arel.sql(Atua::Manifest.trip_on_sql), Arel.sql(trip_km_sql))
        .group_by(&:first).transform_values { |rows| rows.map { |_plate, trip_on, km| [trip_on, km.to_d] } }
    end

    def trip_km_sql
      "COALESCE((#{Atua::Manifest.loaded_km_sql}), 0) + COALESCE((#{Atua::Manifest.empty_km_sql}), 0)"
    end
  end
end
