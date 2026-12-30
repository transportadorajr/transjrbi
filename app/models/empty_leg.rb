class EmptyLeg < ApplicationRecord
  include Sortable
  include Exportable

  STATUSES = %i[calculated unlocated unrouted].freeze
  EXPORT_EXCEPTIONS = %w[next_manifest_code previous_manifest_code next_transport_document_code previous_transport_document_code
                         status_type calculated_at created_at updated_at].freeze
  LOADING_DOCUMENT_FROM = <<~SQL.squish.freeze
    FROM empty_leg_transport_documents links
    JOIN atua_transport_documents documents ON documents.tenant_id = links.tenant_id AND documents.code = links.transport_document_code
    LEFT JOIN macro_regions ON macro_regions.id = documents.origin_macro_region_id
    WHERE links.empty_leg_id = empty_legs.id
    ORDER BY links.id
    LIMIT 1
  SQL
  OVERLAP_MIN_KM = 50
  OVERLAPPING_TRIPS_SQL = <<~SQL.squish.freeze
    empty_legs.distance_km > #{OVERLAP_MIN_KM} AND EXISTS (
      SELECT 1
      FROM atua_manifests previous_trips
      INNER JOIN atua_manifests next_trips ON next_trips.tenant_id = previous_trips.tenant_id
      WHERE previous_trips.tenant_id = empty_legs.tenant_id
        AND previous_trips.code = empty_legs.previous_manifest_code
        AND next_trips.code = empty_legs.next_manifest_code
        AND next_trips.trip_started_at <= previous_trips.closed_at
    )
  SQL
  LAST_DECISION_SQL = <<~SQL.squish.freeze
    SELECT reviews.decision_type
    FROM empty_leg_reviews reviews
    WHERE reviews.tenant_id = empty_legs.tenant_id
      AND reviews.next_manifest_code = empty_legs.next_manifest_code
      AND reviews.previous_manifest_code IS NOT DISTINCT FROM empty_legs.previous_manifest_code
    ORDER BY reviews.id DESC
    LIMIT 1
  SQL
  OTHER_DOCUMENTS = 'other_documents'.freeze
  REISSUED_DOCUMENTS_JOIN = <<~SQL.squish.freeze
    INNER JOIN atua_transport_documents reissued_documents ON reissued_documents.tenant_id = atua_transport_documents.tenant_id
      AND reissued_documents.plate = atua_transport_documents.plate
      AND reissued_documents.sender_code = atua_transport_documents.sender_code
      AND reissued_documents.weight_kg = atua_transport_documents.weight_kg
      AND reissued_documents.goods_invoice_numbers && atua_transport_documents.goods_invoice_numbers
      AND reissued_documents.id <> atua_transport_documents.id
      AND reissued_documents.removed_from_atua_at IS NULL
      AND reissued_documents.canceled_at IS NULL
    INNER JOIN atua_manifest_documents other_documents ON other_documents.tenant_id = reissued_documents.tenant_id
      AND other_documents.branch_name = reissued_documents.branch_name
      AND other_documents.transport_document_number = reissued_documents.number
      AND other_documents.transport_document_series = reissued_documents.series
      AND other_documents.manifest_code <> atua_manifest_documents.manifest_code
      AND other_documents.removed_from_atua_at IS NULL
  SQL

  belongs_to :tenant
  belongs_to :origin, class_name: 'Location', optional: true
  belongs_to :destination, class_name: 'Location', optional: true
  belongs_to :road_route, optional: true
  has_many :empty_leg_transport_documents, dependent: :delete_all
  has_many :transport_documents, through: :empty_leg_transport_documents
  with_options class_name: 'Atua::Manifest', primary_key: %i[tenant_id code], optional: true do
    belongs_to :previous_manifest, foreign_key: %i[tenant_id previous_manifest_code], inverse_of: false
    belongs_to :next_manifest, foreign_key: %i[tenant_id next_manifest_code], inverse_of: :empty_leg
  end
  with_options class_name: 'Atua::TransportDocument', primary_key: %i[tenant_id code], optional: true do
    belongs_to :previous_transport_document, foreign_key: %i[tenant_id previous_transport_document_code], inverse_of: false
    belongs_to :next_transport_document, foreign_key: %i[tenant_id next_transport_document_code], inverse_of: :ce_empty_leg
  end

  enum :status_type, STATUSES.index_with(&:to_s), validate: true
  enum :precision_type, Location::PRECISIONS.index_with(&:to_s), prefix: :precision, validate: { allow_nil: true }

  export_field(:trip_on, :date, &:trip_on)
  export_field(:next_manifest, &:next_trip_label)
  export_field(:origin) { |empty_leg| empty_leg.origin && [empty_leg.origin.city, empty_leg.origin.state].join('/') }
  export_field(:destination) { |empty_leg| empty_leg.destination && [empty_leg.destination.city, empty_leg.destination.state].join('/') }
  export_field(:loading_macro_region) { |empty_leg| empty_leg[:loading_macro_region_name] }
  export_field(:pending_review) { |empty_leg| I18n.t(empty_leg.pending_review?.to_s, scope: 'empty_legs.review_values') }

  sortable :plate
  sortable :distance_km, -> { arel_table[:distance_km] }
  sortable :trip_on, -> { EmptyLeg.trip_at }

  validates :plate, :calculated_at, presence: true
  validates :previous_manifest_code, presence: true, unless: :previous_transport_document_code?
  validates :next_manifest_code, presence: true, unless: :next_transport_document_code?
  validates :next_manifest_code, uniqueness: { scope: :tenant_id }, allow_nil: true
  validates :next_transport_document_code, uniqueness: { scope: :tenant_id }, allow_nil: true
  validates :distance_km, presence: true, numericality: { greater_than_or_equal_to: 0 }, if: :calculated?

  scope :with_next_trip, -> {
    left_joins(:next_manifest, :next_transport_document)
      .where(Atua::Manifest.arel_table[:id].not_eq(nil).or(Atua::TransportDocument.arel_table[:id].not_eq(nil)))
  }
  scope :by_trip_start, ->(date) { with_next_trip.where(trip_on.gteq(date.to_date)) }
  scope :by_trip_end, ->(date) { with_next_trip.where(trip_on.lteq(date.to_date)) }
  scope :by_plate, ->(plate) { where(plate: Atua::Manifest.normalize_plate(plate)) }
  scope :of_own_fleet, ->(own_fleet) { own_fleet&.plates&.any? ? where(plate: own_fleet.plates + OwnFleet::INTERNATIONAL_BILLING_PLATES) : all }
  scope :by_min_distance, ->(distance_km) { where(distance_km: distance_km.to_d..) }
  scope :by_loading_macro_region, ->(macro_region_id) {
    where(loading_macro_region_id.eq(macro_region_id.to_s == MacroRegion::OTHERS ? nil : macro_region_id.to_i))
  }
  scope :by_customer_group, ->(customer_group_id) {
    links = EmptyLegTransportDocument.arel_table

    where(EmptyLegTransportDocument.joins(:transport_document).merge(Atua::TransportDocument.by_customer_group(customer_group_id))
      .where(links[:empty_leg_id].eq(arel_table[:id])).arel.exists)
  }
  scope :with_repeated_documents, -> { where(repeated_documents_exists) }
  scope :overlapping, -> { where(OVERLAPPING_TRIPS_SQL) }
  scope :pending_review, -> { where(pending_review_condition) }
  scope :by_review, ->(value) { value.to_s == '1' ? pending_review : all }
  scope :with_review_flag, -> { select(pending_review_condition.as('pending_review')) }
  scope :with_loading_macro_region, -> { select(arel_table[Arel.star], loading_macro_region_name.as('loading_macro_region_name')) }

  class << self
    def pending_review_condition
      Arel::Nodes::Grouping.new(
        repeated_documents_exists.or(Arel.sql("(#{OVERLAPPING_TRIPS_SQL})")).and(Arel.sql("(#{LAST_DECISION_SQL}) IS DISTINCT FROM 'confirmed'")),
      )
    end

    def repeated_documents_exists
      own = Atua::ManifestDocument.arel_table

      [repeated_documents, reissued_documents].map do |documents|
        documents.where(own[:tenant_id].eq(arel_table[:tenant_id])).where(own[:manifest_code].eq(arel_table[:next_manifest_code])).arel.exists
      end.reduce(:or)
    end

    def repeated_documents
      own = Atua::ManifestDocument.arel_table
      other = own.alias(OTHER_DOCUMENTS)

      Atua::ManifestDocument.active.joins(repeated_documents_join(own, other)).where(valid_manifest_of(other))
    end

    def reissued_documents
      other = Atua::ManifestDocument.arel_table.alias(OTHER_DOCUMENTS)

      Atua::ManifestDocument.active.joins(:transport_document).joins(REISSUED_DOCUMENTS_JOIN).where(valid_manifest_of(other))
    end

    def repeated_documents_join(own, other)
      same_document = %i[tenant_id branch_name transport_document_number transport_document_series].map { |column| other[column].eq(own[column]) }
      condition = same_document.reduce(:and).and(other[:manifest_code].not_eq(own[:manifest_code])).and(other[:removed_from_atua_at].eq(nil))

      own.join(other).on(condition).join_sources
    end

    def valid_manifest_of(document)
      manifests = Atua::Manifest.arel_table

      Atua::Manifest.trips.where(manifests[:tenant_id].eq(document[:tenant_id])).where(manifests[:code].eq(document[:manifest_code])).arel.exists
    end

    def trip_on
      Arel::Nodes::NamedFunction.new('COALESCE', [Arel.sql(Atua::Manifest.trip_on_sql), Arel.sql(Atua::TransportDocument.issued_on_sql)])
    end

    def trip_at
      Arel::Nodes::NamedFunction.new('COALESCE', [Atua::Manifest.trip_at, Atua::TransportDocument.arel_table[:issued_at]])
    end

    def loading_macro_region_id
      Arel.sql("(SELECT documents.origin_macro_region_id #{LOADING_DOCUMENT_FROM})")
    end

    def loading_macro_region_name
      Arel.sql("(SELECT macro_regions.name #{LOADING_DOCUMENT_FROM})")
    end
  end

  def trip_on
    next_manifest&.trip_on || next_transport_document&.issued_at&.to_date
  end

  def pending_review?
    return self[:pending_review] == true if has_attribute?(:pending_review)

    self.class.where(id:).pending_review.exists?
  end

  def overlapping?
    self.class.where(id:).overlapping.exists?
  end

  def reviews
    EmptyLegReview.where(tenant_id:, next_manifest_code:, previous_manifest_code:).recent_first
  end

  def repeated_manifests
    codes = [self.class.repeated_documents, self.class.reissued_documents].flat_map do |documents|
      documents.where(tenant_id:, manifest_code: next_manifest_code).pluck(Atua::ManifestDocument.arel_table.alias(OTHER_DOCUMENTS)[:manifest_code])
    end

    Atua::Manifest.trips.where(tenant_id:, code: codes.uniq).order(:issued_on, :number)
  end

  def next_trip_label
    next_manifest&.number || (next_transport_document && I18n.t('empty_legs.ce', number: next_transport_document.number))
  end
end

# == Schema Information
#
# Table name: empty_legs
#
#  id                               :bigint           not null, primary key
#  calculated_at                    :datetime         not null
#  distance_km                      :decimal(14, 2)
#  next_manifest_code               :bigint
#  next_transport_document_code     :bigint
#  plate                            :string           not null
#  precision_type                   :enum
#  previous_manifest_code           :bigint
#  previous_transport_document_code :bigint
#  status_type                      :enum             not null
#  created_at                       :datetime         not null
#  updated_at                       :datetime         not null
#  destination_id                   :bigint
#  origin_id                        :bigint
#  road_route_id                    :bigint
#  tenant_id                        :bigint           not null
#
# Indexes
#
#  idx_on_tenant_id_previous_transport_document_code_d369482e16    (tenant_id,previous_transport_document_code)
#  index_empty_legs_on_destination_id                              (destination_id)
#  index_empty_legs_on_origin_id                                   (origin_id)
#  index_empty_legs_on_road_route_id                               (road_route_id)
#  index_empty_legs_on_tenant_id_and_next_manifest_code            (tenant_id,next_manifest_code) UNIQUE
#  index_empty_legs_on_tenant_id_and_next_transport_document_code  (tenant_id,next_transport_document_code) UNIQUE
#  index_empty_legs_on_tenant_id_and_plate                         (tenant_id,plate)
#  index_empty_legs_on_tenant_id_and_previous_manifest_code        (tenant_id,previous_manifest_code)
#
# Foreign Keys
#
#  fk_rails_...  (destination_id => locations.id)
#  fk_rails_...  (origin_id => locations.id)
#  fk_rails_...  (road_route_id => road_routes.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
