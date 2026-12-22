module Copilot
  class FindOrdersCommand
    PERIOD = 30.days
    LIMIT = 10
    REPORT_TYPES = %i[transport_documents manifests].freeze

    class << self
      def call(contact, plate: nil, number: nil)
        new(contact, plate:, number:).call
      end
    end

    def initialize(contact, plate: nil, number: nil)
      @contact = contact
      @plate = plate.presence
      @number = number.to_s.gsub(/\D/, '').presence
    end

    def call
      return { status: :missing_filter, last_synced_at: } if contact.profile_administrative? && plate.nil? && number.nil?

      {
        status: manifests.exists? || loose_documents.exists? ? :ok : :not_found,
        last_synced_at:,
        manifests_count: manifests.count,
        manifests: listed_manifests.map { |manifest| manifest_attributes(manifest) },
        documents_without_manifest_count: loose_documents.count,
        documents_without_manifest: loose_documents.order(issued_at: :desc, code: :desc).limit(LIMIT).map { |document| document_attributes(document) },
      }
    end

    private

    attr_reader :contact, :plate, :number

    def last_synced_at
      contact.tenant.last_synced_at_of(REPORT_TYPES)
    end

    def documents
      @documents ||= plate ? contact.transport_documents.by_plate(plate) : contact.transport_documents
    end

    def manifests
      @manifests ||= number ? manifests_by_number : recent_manifests
    end

    def visible_manifests
      contact.tenant.atua_manifests.trips.by_transport_documents(documents)
    end

    def manifests_by_number
      visible_manifests.by_number(number).or(visible_manifests.by_transport_documents(documents.by_number(number)))
    end

    def recent_manifests
      visible_manifests.where(Arel.sql(Atua::Manifest.trip_on_sql).gteq(PERIOD.ago.to_date))
    end

    def listed_manifests
      @listed_manifests ||= manifests.order(Atua::Manifest.trip_at.desc, code: :desc).limit(LIMIT).to_a
    end

    def loose_documents
      @loose_documents ||= begin
        requested = number ? documents.by_number(number) : documents.where(issued_at: PERIOD.ago..)
        on_trip = requested.joins(manifest_documents: :manifest).merge(Atua::ManifestDocument.active).merge(Atua::Manifest.trips)

        requested.where.not(id: on_trip.select(:id))
      end
    end

    def documents_by_manifest
      @documents_by_manifest ||= documents.joins(:manifest_documents).merge(Atua::ManifestDocument.active)
        .where(atua_manifest_documents: { manifest_code: listed_manifests.map(&:code) })
        .select(Atua::TransportDocument.arel_table[Arel.star], Atua::ManifestDocument.arel_table[:manifest_code])
        .order(:issued_at, :code).group_by(&:manifest_code)
    end

    def manifest_attributes(manifest)
      {
        number: manifest.number,
        in_progress: manifest.status == Atua::Manifest::OPEN_STATUS && manifest.closed_at.nil?,
        departure_on: manifest.trip_on,
        closed_at: manifest.closed_at,
        plate: manifest.plate,
        documents: documents_by_manifest.fetch(manifest.code, []).map { |document| document_attributes(document) },
      }
    end

    def document_attributes(document)
      {
        number: document.number,
        issued_at: document.issued_at,
        plate: document.plate,
        trailer_plate: document.trailer_plate,
        origin: place(document.origin_city, document.origin_state),
        destination: place(document.destination_city, document.destination_state),
        sender: document.sender_name,
        recipient: document.recipient_name,
        weight_kg: document.weight_kg,
      }
    end

    def place(city, state)
      [city, state].compact_blank.join('/').presence
    end
  end
end
