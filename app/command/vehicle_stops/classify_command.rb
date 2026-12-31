module VehicleStops
  class ClassifyCommand
    PERIOD = 7.days
    RADIUS_KM = 2
    LOADED_BEFORE_TRIP = 2.days
    LOADED_AFTER_TRIP = 6.hours
    UNLOADED_AFTER_TRIP = 1.day
    SHIPMENT_TOLERANCE = 1.day
    MAX_INTERRUPTION = 2.hours
    UNCLASSIFIED = { kind_type: nil, precision_type: nil, customer_name: nil, city: nil, state: nil, manifest_code: nil }.freeze

    Place = Data.define(:kind, :plate, :period, :reference_at, :customer_name, :street, :city, :state, :manifest_code)
    Match = Data.define(:place, :precision) do
      def attributes
        { kind_type: place.kind, precision_type: precision, customer_name: place.customer_name, city: place.city, state: place.state,
          manifest_code: place.manifest_code }
      end
    end

    class << self
      def call(tenant, client: nil)
        new(tenant, client:).call
      end
    end

    def initialize(tenant, client: nil)
      @tenant = tenant
      @client = client || Tomtom::Client.for(tenant)
    end

    def call
      return if stops.empty?

      matches = matches_by_address
      matches = matches_by_city(matches).merge(matches)
      join_interrupted(matches)
      stops.reject(&:destroyed?).each { |stop| classify(stop, matches[stop]&.attributes || UNCLASSIFIED) }
    end

    private

    attr_reader :tenant, :client

    def join_interrupted(matches)
      stops_by_plate.each_value do |plate_stops|
        plate_stops.each_cons(2) { |earlier, later| join(earlier, later) if interrupted?(earlier, later, matches) }
      end
    end

    def interrupted?(earlier, later, matches)
      match = matches[earlier]

      match&.precision == :address && match == matches[later] && later.arrived_at - earlier.ended_at <= MAX_INTERRUPTION &&
        !adjusted_during?(later.plate, earlier.arrived_at, later.ended_at)
    end

    def join(earlier, later)
      VehicleStop.transaction do
        [earlier, later].each(&:lock!)
        next if earlier.adjusted? || later.adjusted?

        later.update!(arrived_at: earlier.arrived_at)
        earlier.destroy!
      end
    end

    def classify(stop, attributes)
      return if attributes.all? { |name, value| stop[name].to_s == value.to_s }

      stop.with_lock { stop.update!(attributes) unless stop.adjusted? }
    end

    def stops
      @stops ||= recent_stops.reject { |stop| adjusted_during?(stop.plate, stop.arrived_at, stop.ended_at) }
    end

    def adjusted_during?(plate, from, to)
      adjusted_stops.fetch(plate, []).any? { |adjusted| adjusted.arrived_at < to && adjusted.ended_at > from }
    end

    def recent_stops
      tenant.vehicle_stops.not_adjusted.where(last_seen_at: PERIOD.ago..).lasting(VehicleStop::MIN_DURATION).order(:arrived_at).to_a
    end

    def adjusted_stops
      @adjusted_stops ||= tenant.vehicle_stops.adjusted.where(last_seen_at: PERIOD.ago..).group_by(&:plate)
    end

    def matches_by_address
      candidates = places.flat_map { |place| address_stops(place).map { |stop| [stop, place] } }

      closest(candidates, :address)
    end

    def matches_by_city(found)
      located = found.values.map(&:place)
      candidates = (places - located).filter_map do |place|
        stop = stops_of(place).reject { |candidate| found.key?(candidate) }
          .select { |candidate| TrackerAddress.in_city?(candidate.address, place.city, place.state) }.max_by(&:duration)
        [stop, place] if stop
      end

      closest(candidates, :city)
    end

    def closest(candidates, precision)
      candidates.group_by(&:first).to_h do |stop, pairs|
        place = pairs.map(&:last).min_by { |candidate| (candidate.reference_at - stop.ended_at).abs }
        [stop, Match.new(place:, precision:)]
      end
    end

    def address_stops(place)
      nearby = stops_of(place).select { |stop| TrackerAddress.city_and_state(stop.address)&.last == place.state }
      return [] if nearby.empty? || place.street.blank?

      location = locate(place)
      location&.precision_address? ? nearby.select { |stop| GeoDistance.km(stop, location) <= RADIUS_KM } : []
    end

    def stops_of(place)
      stops_by_plate.fetch(place.plate, []).select { |stop| stop.arrived_at <= place.period.last && stop.ended_at >= place.period.first }
    end

    def stops_by_plate
      @stops_by_plate ||= stops.group_by(&:plate)
    end

    def locate(place)
      key = Location.lookup_key_for(street: place.street, city: place.city, state: place.state)
      return Location.find_by(lookup_key: key) if @client_unavailable

      Locations::FindOrCreateCommand.call(street: place.street, city: place.city, state: place.state, client:)
    rescue Tomtom::Error
      @client_unavailable = true
      nil
    end

    def places
      @places ||= (manifests.flat_map { |manifest| manifest_places(manifest) } + shipment_places).uniq
    end

    def manifests
      tenant.atua_manifests.trips.where(plate: stops_by_plate.keys).where.not(trip_started_at: nil)
        .where(Atua::Manifest.arel_table[:closed_at].eq(nil).or(Atua::Manifest.arel_table[:closed_at].gteq(PERIOD.ago - UNLOADED_AFTER_TRIP)))
    end

    def manifest_places(manifest)
      manifest.ordered_documents.filter_map(&:transport_document).flat_map do |document|
        [place_of(manifest, document, :loading), place_of(manifest, document, :unloading)].compact
      end
    end

    def place_of(manifest, document, kind)
      customer = kind == :loading ? document.sender : document.recipient
      city, state = kind == :loading ? [document.origin_city, document.origin_state] : unloading_city(document)
      return if city.blank? || state.blank?

      Place.new(kind:, plate: manifest.plate, period: period_of(manifest, kind), reference_at: reference_of(manifest, kind),
                customer_name: customer&.name, street: street_of(customer, city, state), city:, state:, manifest_code: manifest.code)
    end

    def unloading_city(document)
      recipient = document.recipient
      return [recipient.city, recipient.state] if recipient_in_brazil?(recipient)

      [document.destination_city, document.destination_state]
    end

    def recipient_in_brazil?(recipient)
      recipient.present? && recipient.city.present? && recipient.state.present? && !CommissionRule.foreign_destination?(recipient.state)
    end

    def period_of(manifest, kind)
      return (manifest.trip_started_at - LOADED_BEFORE_TRIP)..(manifest.trip_started_at + LOADED_AFTER_TRIP) if kind == :loading

      manifest.trip_started_at..(reference_of(manifest, kind) + UNLOADED_AFTER_TRIP)
    end

    def reference_of(manifest, kind)
      kind == :loading ? manifest.trip_started_at : manifest.closed_at || now
    end

    def street_of(customer, city, state)
      return unless customer
      return unless Location.normalize(customer.city) == Location.normalize(city) && Location.normalize(customer.state) == Location.normalize(state)

      customer.street
    end

    def shipment_places
      shipments.map do |shipment|
        loading_at = shipment.loading_on.in_time_zone
        Place.new(kind: :loading, plate: shipment.plate, period: (loading_at - SHIPMENT_TOLERANCE)..(loading_at.end_of_day + SHIPMENT_TOLERANCE),
                  reference_at: loading_at, customer_name: shipment.customer_name, street: nil, city: shipment.origin_city.name,
                  state: shipment.origin_city.state, manifest_code: nil)
      end
    end

    def shipments
      tenant.cargo_shipments.not_canceled.where(plate: stops_by_plate.keys, loading_on: (PERIOD.ago.to_date - 1)..).where.not(origin_city_id: nil).preload(:origin_city)
    end

    def now
      @now ||= Time.current
    end
  end
end
