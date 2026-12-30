module Atua
  class Manifest < ApplicationRecord
    include Importable
    include Sortable
    include Exportable
    include EmptyLegDisregardable

    CANCELED_STATUS = 'Cancelado'.freeze
    REJECTED_STATUS = 'Rejeitado'.freeze
    OPEN_STATUS = 'Normal'.freeze
    DISCARDED_STATUSES = [CANCELED_STATUS, REJECTED_STATUS].freeze
    LATER_MANIFESTS_SQL = <<~SQL.squish.freeze
      SELECT 1
      FROM atua_manifest_documents later_documents
      INNER JOIN atua_manifests later_manifests ON later_manifests.tenant_id = later_documents.tenant_id
        AND later_manifests.code = later_documents.manifest_code
      WHERE later_documents.tenant_id = own_documents.tenant_id
        AND later_documents.branch_name = own_documents.branch_name
        AND later_documents.transport_document_number = own_documents.transport_document_number
        AND later_documents.transport_document_series = own_documents.transport_document_series
        AND later_documents.manifest_code <> own_documents.manifest_code
        AND later_documents.removed_from_atua_at IS NULL
        AND later_manifests.removed_from_atua_at IS NULL
        AND (later_manifests.status IS NULL OR later_manifests.status NOT IN (:discarded))
        AND (COALESCE(later_manifests.trip_started_at, later_manifests.departure_on, later_manifests.issued_on), later_manifests.code)
          > (COALESCE(atua_manifests.trip_started_at, atua_manifests.departure_on, atua_manifests.issued_on), atua_manifests.code)
    SQL
    OWN_DOCUMENTS_SQL = <<~SQL.squish.freeze
      SELECT 1
      FROM atua_manifest_documents own_documents
      WHERE own_documents.tenant_id = atua_manifests.tenant_id
        AND own_documents.manifest_code = atua_manifests.code
        AND own_documents.removed_from_atua_at IS NULL
    SQL
    MOVED_TO_OTHER_PLATE_SQL = <<~SQL.squish.freeze
      EXISTS (
        SELECT 1
        FROM atua_transport_documents moved_documents
        WHERE moved_documents.tenant_id = own_documents.tenant_id
          AND moved_documents.branch_name = own_documents.branch_name
          AND moved_documents.number = own_documents.transport_document_number
          AND moved_documents.series = own_documents.transport_document_series
          AND moved_documents.removed_from_atua_at IS NULL
          AND moved_documents.plate <> atua_manifests.plate
          AND EXISTS (#{LATER_MANIFESTS_SQL} AND later_manifests.plate = moved_documents.plate)
      )
    SQL
    SUPERSEDED_SQL = <<~SQL.squish.freeze
      atua_manifests.status = :open AND atua_manifests.closed_at IS NULL AND (
        EXISTS (#{OWN_DOCUMENTS_SQL} AND EXISTS (#{LATER_MANIFESTS_SQL} AND later_manifests.plate = atua_manifests.plate))
        OR (EXISTS (#{OWN_DOCUMENTS_SQL}) AND NOT EXISTS (#{OWN_DOCUMENTS_SQL} AND NOT #{MOVED_TO_OTHER_PLATE_SQL}))
      )
    SQL

    belongs_to :vehicle, class_name: 'Atua::Vehicle', foreign_key: %i[tenant_id plate], primary_key: %i[tenant_id plate],
                         optional: true, inverse_of: :manifests

    has_many :documents, class_name: 'Atua::ManifestDocument', foreign_key: %i[tenant_id manifest_code],
                         primary_key: %i[tenant_id code], inverse_of: :manifest
    has_many :route_documents, -> { active.without_internal_taker.order(:id) }, class_name: 'Atua::ManifestDocument',
                                                                                foreign_key: %i[tenant_id manifest_code],
                                                                                primary_key: %i[tenant_id code], inverse_of: :manifest
    has_many :transport_documents, through: :documents
    has_many :transport_document_manifests, class_name: 'Atua::TransportDocumentManifest',
                                            foreign_key: %i[tenant_id manifest_number branch_name],
                                            primary_key: %i[tenant_id number branch_name], inverse_of: :manifest
    has_many :empty_leg_reviews, -> { recent_first }, class_name: '::EmptyLegReview', foreign_key: %i[tenant_id next_manifest_code],
                                                      primary_key: %i[tenant_id code], inverse_of: :next_manifest
    has_one :empty_leg, class_name: 'EmptyLeg', foreign_key: %i[tenant_id next_manifest_code], primary_key: %i[tenant_id code],
                        inverse_of: :next_manifest

    export_field(:driver, &:main_driver_name)
    export_field(:origin) { |manifest| manifest.origins.map { |city, state| [city, state].compact.join('/') } }
    export_field(:destination) { |manifest| manifest.final_destination&.compact&.join('/') }
    export_field(:customer_group, &:customer_groups)
    export_field(:weight_kg, :decimal, &:weight_kg)
    export_field(:loaded_km, :decimal) { |manifest| manifest[:loaded_km] }
    export_field(:gross, :money) { |manifest| manifest[:gross_cents] }
    export_field(:net, :money) { |manifest| manifest[:net_cents] }
    export_field(:gross_per_km, :money) { |manifest| manifest[:gross_per_km_cents] }
    export_field(:net_per_km, :money) { |manifest| manifest[:net_per_km_cents] }
    export_field(:duration_hours, :decimal) { |manifest| manifest[:duration_seconds]&.fdiv(TripDuration::SECONDS_PER_HOUR)&.round(2) }
    export_field(:net_per_hour, :money) { |manifest| manifest[:net_per_hour_cents] }

    monetize :goods_value_cents, allow_nil: true

    sortable :gross_per_km, -> { Arel.sql('gross_per_km_cents') }
    sortable :net_per_km, -> { Arel.sql('net_per_km_cents') }
    sortable :duration, -> { Arel.sql('duration_seconds') }
    sortable :net_per_hour, -> { Arel.sql('net_per_hour_cents') }

    validates :code, presence: true, uniqueness: { scope: :tenant_id }
    validates :number, presence: true

    scope :by_period, ->(start_date, end_date) { where(issued_on: date_range(start_date, end_date)) }
    scope :by_period_start, ->(date) { by_period(date, nil) }
    scope :by_period_end, ->(date) { by_period(nil, date) }
    scope :by_number, ->(number) { where(number: number.to_s.strip) }
    scope :by_departure_period, ->(start_date, end_date) { where(departure_on: date_range(start_date, end_date)) }
    scope :by_plate, ->(plate) { where(plate: normalize_plate(plate)) }
    scope :by_status, ->(status) { where(status:) }
    scope :not_canceled, -> { where.not(status: CANCELED_STATUS).or(where(status: nil)) }
    scope :canceled, -> { where(status: CANCELED_STATUS) }
    scope :not_rejected, -> { where.not(status: REJECTED_STATUS).or(where(status: nil)) }
    scope :superseded, -> { where(SUPERSEDED_SQL, open: OPEN_STATUS, discarded: DISCARDED_STATUSES) }
    scope :not_superseded, -> { where.not(SUPERSEDED_SQL, open: OPEN_STATUS, discarded: DISCARDED_STATUSES) }
    scope :opened, -> { where(status: OPEN_STATUS) }
    scope :with_transport_documents, -> {
      documents = ManifestDocument.arel_table

      where(ManifestDocument.active.joins(:transport_document)
        .where(documents[:tenant_id].eq(arel_table[:tenant_id]))
        .where(documents[:manifest_code].eq(arel_table[:code])).arel.exists)
    }
    scope :with_agreed_transport_documents, -> {
      documents = ManifestDocument.arel_table

      where(ManifestDocument.active.joins(:transport_document).merge(TransportDocument.not_disagreed)
        .where(documents[:tenant_id].eq(arel_table[:tenant_id]))
        .where(documents[:manifest_code].eq(arel_table[:code])).arel.exists)
    }
    scope :trips, -> { active.not_canceled.not_rejected.not_superseded.with_agreed_transport_documents.where.not(plate: [nil, '']) }
    scope :empty_leg_trips, -> { trips.not_empty_leg_disregarded }
    scope :by_transport_documents, ->(transport_documents) {
      documents = ManifestDocument.arel_table

      where(ManifestDocument.active.joins(:transport_document).merge(TransportDocument.active.not_canceled.merge(transport_documents))
        .where(documents[:tenant_id].eq(arel_table[:tenant_id]))
        .where(documents[:manifest_code].eq(arel_table[:code])).arel.exists)
    }
    scope :by_driver, ->(code) { by_transport_documents(TransportDocument.by_driver(code)) }
    scope :by_customer_group, ->(customer_group_id) { by_transport_documents(TransportDocument.by_customer_group(customer_group_id)) }
    scope :by_taker, ->(code) { by_transport_documents(TransportDocument.by_taker(code)) }
    scope :by_product_group, ->(product_group_id) { by_transport_documents(TransportDocument.by_product_group(product_group_id)) }
    scope :by_product, ->(product_id) { by_transport_documents(TransportDocument.by_product(product_id)) }
    scope :by_truck_group, ->(truck_group, grouped_periods) {
      by_transport_documents(TransportDocument.by_truck_group(truck_group, grouped_periods))
    }
    scope :without_truck_group, ->(truck_group, grouped_periods) {
      by_transport_documents(TransportDocument.without_truck_group(truck_group, grouped_periods))
    }

    scope :with_freight_totals, -> {
      select(
        arel_table[Arel.star],
        Arel::Nodes::Grouping.new(gross_freight).as('gross_cents'),
      )
    }

    class << self
      def with_trip_totals(manifests)
        totals = manifests.with_freight_totals.select(Arel::Nodes::Grouping.new(net_freight).as('net_cents'), Arel::Nodes::Grouping.new(Arel.sql(loaded_km_sql)).as('loaded_km'),
                                                      Arel::Nodes::Grouping.new(Arel.sql(duration_seconds_sql)).as('duration_seconds'))

        from(totals, table_name).select(arel_table[Arel.star], per_km('gross_cents').as('gross_per_km_cents'),
                                        per_km('net_cents').as('net_per_km_cents'), per_hour('net_cents').as('net_per_hour_cents'))
      end

      def duration_seconds_sql
        <<~SQL.squish
          CASE WHEN atua_manifests.closed_at > atua_manifests.trip_started_at
            THEN EXTRACT(EPOCH FROM atua_manifests.closed_at - atua_manifests.trip_started_at)
          END
        SQL
      end

      def in_progress_sql
        'atua_manifests.closed_at IS NULL AND atua_manifests.trip_started_at IS NOT NULL'
      end

      def per_hour(cents_column)
        seconds = arel_table[:duration_seconds]
        cents = Arel::Nodes::Multiplication.new(arel_table[cents_column], Arel::Nodes.build_quoted(TripDuration::SECONDS_PER_HOUR))
        per_hour = Arel::Nodes::NamedFunction.new('ROUND', [Arel::Nodes::Division.new(cents, seconds)])

        Arel::Nodes::Case.new.when(seconds.gteq(TripDuration::MIN_MEASURED.to_i)).then(per_hour)
      end

      def gross_freight(documents = trip_documents)
        Arel::Nodes::Addition.new(
          Arel::Nodes::Grouping.new(documents.select(TransportDocument.sum_or_zero(TransportDocument.fleet_freight)).arel),
          missing_documents_freight,
        )
      end

      def net_freight(documents = trip_documents)
        Arel::Nodes::Addition.new(
          Arel::Nodes::Grouping.new(documents.select(TransportDocument.sum_or_zero(TransportDocument.fleet_net_freight)).arel),
          missing_documents_freight,
        )
      end

      def missing_documents_freight
        Arel::Nodes::Grouping.new(documents_without_active_transport_document.select(TransportDocument.sum_or_zero(ManifestDocument.arel_table[:freight_cents])).arel)
      end

      def documents_without_active_transport_document
        documents = ManifestDocument.arel_table
        transport_documents = TransportDocument.arel_table
        transport_document = TransportDocument.active.or(TransportDocument.canceled).or(TransportDocument.disagreed).or(TransportDocument.fiscally_canceled)
          .where(transport_documents[:tenant_id].eq(documents[:tenant_id]))
          .where(transport_documents[:number].eq(documents[:transport_document_number]))
          .where(transport_documents[:series].eq(documents[:transport_document_series]))
          .where(transport_documents[:branch_name].eq(documents[:branch_name]))

        ManifestDocument.active.without_internal_taker
          .where(documents[:tenant_id].eq(arel_table[:tenant_id]))
          .where(documents[:manifest_code].eq(arel_table[:code]))
          .where(transport_document.arel.exists.not)
      end

      def trip_documents
        documents = ManifestDocument.arel_table

        TransportDocument.active.not_canceled.without_ce.joins(:manifest_documents).merge(ManifestDocument.active)
          .where(documents[:tenant_id].eq(arel_table[:tenant_id]))
          .where(documents[:manifest_code].eq(arel_table[:code]))
      end

      def first_trip_documents
        trip_documents.where(<<~SQL.squish, open: OPEN_STATUS, discarded: DISCARDED_STATUSES)
          NOT EXISTS (
            SELECT 1
            FROM atua_manifest_documents earlier_documents
            INNER JOIN atua_manifests earlier_manifests ON earlier_manifests.tenant_id = earlier_documents.tenant_id
              AND earlier_manifests.code = earlier_documents.manifest_code
            WHERE earlier_documents.tenant_id = atua_transport_documents.tenant_id
              AND earlier_documents.transport_document_number = atua_transport_documents.number
              AND earlier_documents.transport_document_series = atua_transport_documents.series
              AND earlier_documents.branch_name = atua_transport_documents.branch_name
              AND earlier_documents.removed_from_atua_at IS NULL
              AND earlier_manifests.removed_from_atua_at IS NULL
              AND (earlier_manifests.status IS NULL OR earlier_manifests.status NOT IN (:discarded))
              AND COALESCE(earlier_manifests.plate, '') <> ''
              AND NOT (earlier_manifests.status = :open AND earlier_manifests.closed_at IS NULL AND earlier_manifests.plate = atua_manifests.plate)
              AND (earlier_manifests.plate IS DISTINCT FROM atua_transport_documents.plate,
                   COALESCE(earlier_manifests.trip_started_at, earlier_manifests.departure_on, earlier_manifests.issued_on), earlier_manifests.code)
                < (atua_manifests.plate IS DISTINCT FROM atua_transport_documents.plate,
                   COALESCE(atua_manifests.trip_started_at, atua_manifests.departure_on, atua_manifests.issued_on), atua_manifests.code)
          )
        SQL
      end

      def trip_at
        Arel::Nodes::NamedFunction.new('COALESCE', [arel_table[:trip_started_at], arel_table[:departure_on], arel_table[:issued_on]])
      end

      def last_trip_before(tenant_id, plate, time, code: nil)
        before = trip_at.lt(time)
        before = before.or(trip_at.eq(time).and(arel_table[:code].lt(code))) if code

        empty_leg_trips.where(tenant_id:, plate:).where(before).select(arel_table[Arel.star], trip_at.as('trip_time'))
          .order(trip_at.desc, code: :desc).first
      end

      def trip_on_sql
        started_on = "(atua_manifests.trip_started_at AT TIME ZONE 'UTC' AT TIME ZONE #{connection.quote(Time.zone.tzinfo.name)})::date"

        "COALESCE(#{started_on}, atua_manifests.departure_on, atua_manifests.issued_on)"
      end

      def per_km(cents_column)
        loaded_km = Arel::Nodes::NamedFunction.new('NULLIF', [arel_table[:loaded_km], Arel::Nodes.build_quoted(0)])

        Arel::Nodes::NamedFunction.new('ROUND', [Arel::Nodes::Division.new(arel_table[cents_column], loaded_km)])
      end

      def loaded_km_sql
        <<~SQL.squish
          SELECT MAX(GREATEST(COALESCE(distances.calculated_distance_km, 0), COALESCE(distances.document_distance_km, 0)))
          FROM atua_manifest_documents distances
          WHERE distances.tenant_id = atua_manifests.tenant_id AND distances.manifest_code = atua_manifests.code
            AND distances.removed_from_atua_at IS NULL
        SQL
      end

      def empty_km_sql
        <<~SQL.squish
          SELECT empty_legs.distance_km
          FROM empty_legs
          WHERE empty_legs.tenant_id = atua_manifests.tenant_id AND empty_legs.next_manifest_code = atua_manifests.code
            AND empty_legs.status_type = 'calculated'
        SQL
      end
    end

    def canceled?
      status == CANCELED_STATUS
    end

    def rejected?
      status == REJECTED_STATUS
    end

    def superseded?
      status == OPEN_STATUS && closed_at.nil? && self.class.superseded.exists?(id:)
    end

    def replacements
      return self.class.none unless superseded?

      same_documents = documents.active.map do |document|
        ManifestDocument.active.where(tenant_id:, **document.slice(:branch_name, :transport_document_number, :transport_document_series).symbolize_keys)
      end

      self.class.trips.where(tenant_id:, code: same_documents.reduce(:or).select(:manifest_code)).where(self.class.trip_at.gteq(trip_time))
        .order(:issued_on, :number)
    end

    def disagreed?
      linked = documents.active.joins(:transport_document)

      linked.merge(TransportDocument.disagreed).exists? && !linked.merge(TransportDocument.not_disagreed).exists?
    end

    def trip_on
      trip_started_at&.to_date || departure_on || issued_on
    end

    def trip?
      active? && !canceled? && !rejected? && plate.present? && !superseded? && !disagreed?
    end

    def empty_leg_trip?
      trip? && !empty_leg_disregarded?
    end

    def empty_leg_recalculation_on
      issued_on
    end

    def duration
      TripDuration.between(trip_started_at, closed_at)
    end

    def in_progress?
      closed_at.nil? && trip_started_at.present?
    end

    def elapsed
      TripDuration.between(trip_started_at, Time.current) if in_progress?
    end

    def missing_documents_freight
      Money.from_cents(self.class.where(id:).pick(self.class.missing_documents_freight))
    end

    def previous_trip
      started_at = trip_time

      [self.class.last_trip_before(tenant_id, plate, started_at, code:), TransportDocument.last_ce_trip_before(tenant_id, plate, started_at)]
        .compact.max_by(&:trip_time)
    end

    def trip_time
      self[:trip_time] || self.class.where(id:).pick(self.class.trip_at)
    end

    def leg_documents
      ordered_documents
    end

    def origins
      route_cities(:origin_city, :origin_state)
    end

    def destinations
      route_cities(:destination_city, :destination_state)
    end

    def final_destination
      document = route_documents.select(&:on_route?).reverse.find { |route_document| route_document.destination_city.present? }

      [document.destination_city, document.destination_state] if document
    end

    def drivers
      route_documents.select(&:on_route?).filter_map { |document| document.transport_document&.driver_name.presence }.uniq
    end

    def main_driver_name
      document = route_documents.select(&:on_route?).filter_map(&:transport_document)
        .select { |transport_document| transport_document.driver_code && transport_document.document_kind != MapTransportDocumentsCommand::DOCUMENT_KINDS['CE'] }
        .min_by { |transport_document| [-transport_document.freight_cents.to_i, transport_document.id] }

      document&.driver_display_name
    end

    def customer_groups
      route_documents.select(&:on_route?).filter_map { |document| document.transport_document&.customer_group_name.presence }.uniq
    end

    def weight_kg
      weights = route_documents.select(&:on_route?).filter_map(&:weight_kg)
      weights.sum if weights.any?
    end

    def ordered_documents
      documents.active.preload(transport_document: %i[sender recipient]).to_a
        .reject { |document| document.transport_document&.canceled_at }
        .sort_by { |document| [document.transport_document&.issued_at.to_i, document.id] }
    end

    private

    def route_cities(city, state)
      route_documents.select(&:on_route?).map { |document| [document[city], document[state]] }
        .select { |(name, _)| name.present? }.uniq
    end
  end
end

# == Schema Information
#
# Table name: atua_manifests
#
#  id                          :bigint           not null, primary key
#  access_key                  :string
#  branch_name                 :string
#  closed_at                   :datetime
#  code                        :bigint           not null
#  company_city                :string
#  company_state               :string
#  departure_on                :date
#  empty_leg_disregarded_at    :datetime
#  goods_value_cents           :bigint
#  imported_at                 :datetime         not null
#  issued_on                   :date
#  model                       :integer
#  notes                       :text
#  number                      :string           not null
#  plate                       :string
#  raw_data                    :jsonb            not null
#  removed_from_atua_at        :datetime
#  series                      :integer
#  status                      :string
#  trip_started_at             :datetime
#  created_at                  :datetime         not null
#  updated_at                  :datetime         not null
#  atua_import_id              :bigint
#  empty_leg_disregarded_by_id :bigint
#  tenant_id                   :bigint           not null
#
# Indexes
#
#  index_atua_manifests_on_atua_import_id                        (atua_import_id)
#  index_atua_manifests_on_empty_leg_disregarded_by_id           (empty_leg_disregarded_by_id)
#  index_atua_manifests_on_tenant_id_and_code                    (tenant_id,code) UNIQUE
#  index_atua_manifests_on_tenant_id_and_departure_on            (tenant_id,departure_on)
#  index_atua_manifests_on_tenant_id_and_issued_on               (tenant_id,issued_on)
#  index_atua_manifests_on_tenant_id_and_number_and_branch_name  (tenant_id,number,branch_name)
#  index_atua_manifests_on_tenant_id_and_plate                   (tenant_id,plate)
#  index_atua_manifests_on_tenant_id_and_status                  (tenant_id,status)
#
# Foreign Keys
#
#  fk_rails_...  (atua_import_id => atua_imports.id) ON DELETE => nullify
#  fk_rails_...  (empty_leg_disregarded_by_id => users.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
