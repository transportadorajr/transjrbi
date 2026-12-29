class VehicleStopForm < BaseForm
  STOP_ATTRIBUTES = %i[plate kind_type customer_name arrived_at left_at].freeze

  attribute :plate, :string
  attribute :kind_type, :string
  attribute :customer_name, :string
  attribute :arrived_at, Types::ZonedDateTimeType.new
  attribute :left_at, Types::ZonedDateTimeType.new

  before_validation :normalize_fields

  validates(*STOP_ATTRIBUTES, presence: true)
  validates :kind_type, inclusion: { in: VehicleStop::KINDS.map(&:to_s) }, allow_blank: true
  validate :plate_must_be_in_the_fleet
  validate :left_at_must_follow_arrived_at
  validate :left_at_must_not_be_in_the_future
  validate :period_must_be_free

  attr_accessor :tenant, :user
  attr_writer :vehicle_stop

  delegate :id, :persisted?, to: :vehicle_stop

  class << self
    def for_vehicle_stop(vehicle_stop, user:)
      form = new(tenant: vehicle_stop.tenant, user:, **vehicle_stop.slice(*STOP_ATTRIBUTES).symbolize_keys)
      form.vehicle_stop = vehicle_stop
      form
    end
  end

  def vehicle_stop
    @vehicle_stop ||= tenant.vehicle_stops.new(source_type: :manual)
  end

  def available_plates
    (tenant.atua_vehicles.own_tractors.active.distinct.pluck(:plate) | [vehicle_stop.plate].compact).sort
  end

  def submit
    vehicle_stop.update!(plate:, kind_type:, customer_name:, arrived_at:, left_at:, last_seen_at: left_at, adjusted_by: user, adjusted_at: Time.current)
  end

  private

  def normalize_fields
    self.customer_name = customer_name.to_s.squish.presence
  end

  def plate_must_be_in_the_fleet
    errors.add(:plate, :inclusion) if plate.present? && available_plates.exclude?(plate)
  end

  def left_at_must_follow_arrived_at
    return if arrived_at.blank? || left_at.blank? || left_at > arrived_at

    errors.add(:left_at, :before_arrival)
  end

  def left_at_must_not_be_in_the_future
    errors.add(:left_at, :in_the_future) if left_at.present? && left_at > Time.current
  end

  def period_must_be_free
    return if errors.any?

    other = tenant.vehicle_stops.classified.where(plate:).where.not(id:).overlapping(arrived_at, left_at).order(:arrived_at).first
    errors.add(:arrived_at, :taken, customer: other.customer_name, time: I18n.l(other.arrived_at, format: :date_time)) if other
  end
end
