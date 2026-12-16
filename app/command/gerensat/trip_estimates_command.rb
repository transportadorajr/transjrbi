module Gerensat
  class TripEstimatesCommand
    CACHE_KEY = 'gerensat/trip_estimates'.freeze
    CACHE_TTL = 5.minutes

    Estimate = Data.define(:plate, :estimated_arrival_at, :logistic_status, :remaining_distance_meters, :position, :recorded_at) do
      def remaining_km
        (remaining_distance_meters / 1000.0).round if remaining_distance_meters
      end
    end

    class << self
      def call(client: nil)
        new(client:).call
      end
    end

    def initialize(client: nil)
      @client = client
    end

    def call
      return {} unless Gerensat.configured?

      Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_TTL) { fetch_estimates }.transform_values { |attributes| Estimate.new(**attributes) }
    rescue Gerensat::Error => e
      Rails.error.report(e)
      {}
    end

    private

    attr_reader :client

    def fetch_estimates
      (client || Gerensat::Client.new).last_positions(with_trip: true).each_with_object({}) do |position, estimates|
        plate = Atua::TransportDocument.normalize_plate(position.plate)
        next if plate.blank?

        estimates[plate] = attributes_for(position, plate)
      end
    end

    def attributes_for(position, plate)
      progress = position.trip&.progress

      {
        plate:, estimated_arrival_at: progress&.estimated_arrival_at, logistic_status: progress&.logistic_status,
        remaining_distance_meters: progress&.remaining_distance_meters, position: position.position.presence, recorded_at: position.recorded_at
      }
    end
  end
end
