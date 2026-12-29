module VehicleStops
  class RecordCommand
    RADIUS_KM = 0.5
    MAX_SILENCE = 12.hours

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      positions.each { |position| VehicleStop.transaction { record(position, ongoing_stops[position.plate]) } }
    end

    private

    attr_reader :tenant

    def positions
      tenant.vehicle_positions.where(plate: tenant.atua_vehicles.own_tractors.active.select(:plate))
        .where.not(recorded_at: nil).where.not(latitude: nil).where.not(longitude: nil)
    end

    def ongoing_stops
      @ongoing_stops ||= tenant.vehicle_stops.ongoing.index_by(&:plate)
    end

    def record(position, stop)
      return if stop && position.recorded_at <= stop.last_seen_at
      return stop.update!(last_seen_at: position.recorded_at) if stop && still_there?(position, stop)

      finish(stop) if stop
      start(position) unless position.at_base?
    end

    def still_there?(position, stop)
      !position.at_base? && position.recorded_at - stop.last_seen_at <= MAX_SILENCE && GeoDistance.km(stop, position) <= RADIUS_KM
    end

    def finish(stop)
      stop.duration >= VehicleStop::MIN_DURATION ? stop.update!(left_at: stop.last_seen_at) : stop.destroy!
    end

    def start(position)
      tenant.vehicle_stops.create!(plate: position.plate, arrived_at: position.recorded_at, last_seen_at: position.recorded_at,
                                   latitude: position.latitude, longitude: position.longitude, address: position.address)
    end
  end
end
