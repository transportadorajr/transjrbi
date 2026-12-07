module WorkSchedules
  class CurrentTripsCommand
    class << self
      def call(tenant, driver_codes, date)
        new(tenant, driver_codes, date).call
      end
    end

    def initialize(tenant, driver_codes, date)
      @tenant = tenant
      @driver_codes = driver_codes && Array(driver_codes).compact.uniq
      @date = date
    end

    def call
      return {} if driver_codes && driver_codes.empty?

      latest = covering_trips.group_by(&:first).transform_values { |trips| trips.max_by { |trip| [trip[2], trip[1]] }[1] }
      manifests = tenant.atua_manifests.where(id: latest.values).preload(route_documents: :transport_document).index_by(&:id)

      latest.transform_values { |id| manifests[id] }
    end

    private

    attr_reader :tenant, :driver_codes, :date

    def covering_trips
      trips.filter_map do |(code, id, started_at, departure_on, issued_on, closed_at)|
        start = started_at&.to_date || departure_on || issued_on
        next if start.nil? || start > date

        finish = closed_at&.to_date || (started_at ? Date.current : start)
        [code, id, start] if finish >= date
      end
    end

    def transport_documents
      documents = Atua::TransportDocument.active.not_canceled
      driver_codes.nil? ? documents.where.not(driver_code: nil) : documents.where(driver_code: driver_codes)
    end

    def trips
      manifests = Atua::Manifest.arel_table
      documents = Atua::TransportDocument.arel_table

      Atua::ManifestDocument.active.where(tenant:).joins(:manifest, :transport_document)
        .merge(Atua::Manifest.trips)
        .merge(transport_documents)
        .where(manifests[:closed_at].eq(nil).or(manifests[:closed_at].gteq(date.beginning_of_day)))
        .distinct
        .pluck(documents[:driver_code], manifests[:id], manifests[:trip_started_at], manifests[:departure_on], manifests[:issued_on],
               manifests[:closed_at])
    end
  end
end
