module Vehicles
  class CurrentOdometerCommand
    SOURCES = %i[atua calculated].freeze

    Odometer = Data.define(:reading_km, :read_on, :driven_km, :source) do
      def current_km
        reading_km + driven_km
      end
    end

    class << self
      def call(tenant, plates, on: nil)
        new(tenant, plates, on:).call
      end
    end

    def initialize(tenant, plates, on: nil)
      @tenant = tenant
      @plates = plates.compact_blank.uniq
      @on = on
    end

    def call
      plates.filter_map do |plate|
        odometer = atua_odometers[plate] || calculated_odometer(plate)
        [plate, odometer] if odometer
      end.to_h
    end

    private

    attr_reader :tenant, :plates, :on

    def calculated_odometer(plate)
      read_on, reading_km = readings[plate]
      return if read_on.nil?

      Odometer.new(reading_km:, read_on:, driven_km: driven_km(plate, read_on), source: :calculated)
    end

    def readings
      @readings ||= (change_readings + order_readings).select { |_plate, read_on, _km| on.nil? || read_on <= on }.group_by(&:first)
        .transform_values { |rows| rows.map { |row| row.drop(1) }.max_by { |read_on, km| [read_on, km] } }
    end

    def change_readings
      tenant.vehicle_component_changes.not_odometer_review.where(plate: plates).group(:plate, :changed_on).maximum(:odometer_km)
        .map { |(plate, read_on), km| [plate, read_on, km] }
    end

    def order_readings
      tenant.maintenance_orders.where(plate: plates).where.not(odometer_km: nil).where.not(status_type: :cancelled)
        .pluck(:plate, :opened_at, :odometer_km).map { |plate, opened_at, km| [plate, opened_at.to_date, km] }
    end

    def atua_odometers
      @atua_odometers ||= atua_vehicles_read_on_time
        .pluck(:plate, :odometer_updated_at, :odometer_km).group_by(&:first)
        .transform_values do |rows|
          _plate, updated_at, km = rows.max_by(&:last)
          Odometer.new(reading_km: km, read_on: updated_at.to_date, driven_km: 0, source: :atua)
        end
    end

    def atua_vehicles_read_on_time
      vehicles = tenant.atua_vehicles.active.where(plate: plates).where(Atua::Vehicle.arel_table[:odometer_km].gt(0))
      on ? vehicles.where(odometer_updated_at: ..on.end_of_day) : vehicles
    end

    def driven_km(plate, read_on)
      trips.fetch(plate, []).sum(BigDecimal('0')) { |trip_on, km| trip_on > read_on && (on.nil? || trip_on <= on) ? km : 0 }.round.to_i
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
