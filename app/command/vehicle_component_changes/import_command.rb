module VehicleComponentChanges
  class ImportCommand
    OLD_PLATE_PATTERN = /\A([A-Z]{3}\d)(\d)(\d{2})\z/

    Result = Data.define(:created, :updated, :skipped)

    class << self
      def call(tenant, rows)
        new(tenant, rows).call
      end
    end

    def initialize(tenant, rows)
      @tenant = tenant
      @rows = rows
      @counts = Hash.new(0)
    end

    def call
      VehicleComponentChange.transaction do
        rows.each { |values| import(values) }
      end

      Result.new(created: counts[:created], updated: counts[:updated], skipped: counts[:skipped])
    end

    private

    attr_reader :tenant, :rows, :counts

    def import(values)
      plate = tractor_plate(Atua::Vehicle.normalize_plate(values[:plate]))
      odometer_km = integer(values[:odometer_km])
      changed_on = date(values[:changed_on])
      return counts[:skipped] += 1 if plate.nil? || odometer_km.nil? || changed_on.nil?

      change = tenant.vehicle_component_changes.find_or_initialize_by(plate:, component_type: :oil, changed_on:)
      change.assign_attributes(odometer_km:, interval_km: interval_km(odometer_km, integer(values[:next_change_km])))
      counts[outcome(change)] += 1
      change.save!
    end

    def tractor_plate(plate)
      return plate if tractor_plates.include?(plate)

      match = OLD_PLATE_PATTERN.match(plate.to_s)
      return if match.nil?

      mercosul_plate = "#{match[1]}#{('A'.ord + match[2].to_i).chr}#{match[3]}"
      mercosul_plate if tractor_plates.include?(mercosul_plate)
    end

    def tractor_plates
      @tractor_plates ||= tenant.atua_vehicles.own_tractors.pluck(:plate).to_set
    end

    def outcome(change)
      return :created if change.new_record?

      change.changed? ? :updated : :skipped
    end

    def interval_km(odometer_km, next_change_km)
      interval = next_change_km.to_i - odometer_km
      interval.positive? ? interval : VehicleComponentChange.default_interval_km(:oil)
    end

    def date(value)
      return value.to_date if value.respond_to?(:to_date) && !value.is_a?(String)

      Date.strptime(value.to_s.strip, '%d/%m/%Y')
    rescue Date::Error
      nil
    end

    def integer(value)
      Integer(value.to_s.strip.delete('.').split(',').first, exception: false)
    end
  end
end
