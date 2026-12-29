class VehicleStop < ApplicationRecord
  include Sortable
  include Exportable
  include SameTenant

  KINDS = %i[loading unloading].freeze
  PRECISIONS = %i[address city].freeze
  SOURCES = %i[tracker manual].freeze
  MIN_DURATION = 30.minutes
  EXPORT_EXCEPTIONS = %w[last_seen_at latitude longitude address source_type manifest_code created_at updated_at].freeze
  DURATION_SECONDS_SQL = 'EXTRACT(EPOCH FROM COALESCE(vehicle_stops.left_at, vehicle_stops.last_seen_at) - vehicle_stops.arrived_at)'.freeze

  sortable :plate
  sortable :customer_name
  sortable :arrived_at, -> { arel_table[:arrived_at] }
  sortable :duration, -> { Arel.sql(DURATION_SECONDS_SQL) }

  belongs_to :tenant
  belongs_to :adjusted_by, class_name: 'User', optional: true, inverse_of: :adjusted_vehicle_stops

  export_field(:duration_hours, :decimal) { |stop| stop.duration.fdiv(1.hour).round(2) }
  export_field(:adjusted_by) { |stop| stop.adjusted_by&.name }

  enum :kind_type, KINDS.index_with(&:to_s), validate: { allow_nil: true }
  enum :precision_type, PRECISIONS.index_with(&:to_s), prefix: :precision, validate: { allow_nil: true }
  enum :source_type, SOURCES.index_with(&:to_s), prefix: :source, validate: true

  validates :plate, :arrived_at, :last_seen_at, presence: true
  validates :left_at, comparison: { greater_than: :arrived_at }, allow_nil: true, if: :arrived_at
  validates_same_tenant :adjusted_by

  scope :ongoing, -> { where(left_at: nil) }
  scope :finished, -> { where.not(left_at: nil) }
  scope :classified, -> { where.not(kind_type: nil) }
  scope :adjusted, -> { where.not(adjusted_at: nil) }
  scope :not_adjusted, -> { where(adjusted_at: nil) }
  scope :lasting, ->(duration) { where("#{DURATION_SECONDS_SQL} >= ?", duration.to_i) }
  scope :overlapping, ->(from, to) {
    where(arrived_at: ...to).where(Arel::Nodes::NamedFunction.new('COALESCE', [arel_table[:left_at], arel_table[:last_seen_at]]).gt(from))
  }
  scope :arrived_from, ->(date) { (date = parse_date(date)) ? where(arrived_at: date.beginning_of_day..) : all }
  scope :arrived_until, ->(date) { (date = parse_date(date)) ? where(arrived_at: ..date.end_of_day) : all }
  scope :by_customer_name, ->(name) { where(arel_table[:customer_name].matches("%#{sanitize_sql_like(name.squish)}%")) }
  scope :by_plate, ->(plate) { where(plate: Atua::TransportDocument.normalize_plate(plate)) }
  scope :by_kind, ->(kind) { kind_types.key?(kind) ? where(kind_type: kind) : all }

  class << self
    def average_durations
      seconds = finished.classified.group(:kind_type).average(Arel.sql(DURATION_SECONDS_SQL))

      KINDS.index_with { |kind| seconds[kind.to_s]&.round }
    end

    def parse_date(value)
      value.to_s.to_date
    rescue Date::Error
      nil
    end
  end

  def ongoing?
    left_at.nil?
  end

  def adjusted?
    adjusted_at.present?
  end

  def ended_at
    left_at || last_seen_at
  end

  def duration
    (ended_at - arrived_at).round
  end
end

# == Schema Information
#
# Table name: vehicle_stops
#
#  id             :bigint           not null, primary key
#  address        :string
#  adjusted_at    :datetime
#  arrived_at     :datetime         not null
#  city           :string
#  customer_name  :string
#  kind_type      :enum
#  last_seen_at   :datetime         not null
#  latitude       :float
#  left_at        :datetime
#  longitude      :float
#  manifest_code  :bigint
#  plate          :string           not null
#  precision_type :enum
#  source_type    :enum             default("tracker"), not null
#  state          :string
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  adjusted_by_id :bigint
#  tenant_id      :bigint           not null
#
# Indexes
#
#  index_vehicle_stops_on_adjusted_by_id                      (adjusted_by_id)
#  index_vehicle_stops_on_ongoing_plate                       (tenant_id,plate) UNIQUE WHERE (left_at IS NULL)
#  index_vehicle_stops_on_tenant_id_and_arrived_at            (tenant_id,arrived_at)
#  index_vehicle_stops_on_tenant_id_and_plate_and_arrived_at  (tenant_id,plate,arrived_at)
#
# Foreign Keys
#
#  fk_rails_...  (adjusted_by_id => users.id) ON DELETE => nullify
#  fk_rails_...  (tenant_id => tenants.id)
#
