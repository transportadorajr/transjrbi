class VehicleComponentChangeForm < BaseForm
  PERMITTED_ATTRIBUTES = %i[plate component_type changed_on odometer_km interval_km notes].freeze

  attribute :plate, :string
  attribute :component_type, :string
  attribute :changed_on, :date
  attribute :odometer_km, :integer
  attribute :interval_km, :integer
  attribute :notes, :string

  enum :component_type, VehicleComponentChange::COMPONENTS

  before_validation :normalize_fields

  validates :plate, :component_type, :changed_on, :odometer_km, :interval_km, presence: true
  validates :component_type, inclusion: { in: VehicleComponentChange::COMPONENTS.map(&:to_s) }, allow_blank: true
  validates :odometer_km, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validates :interval_km, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate :plate_must_be_an_own_tractor
  validate :component_must_fit_the_vehicle
  validate :changed_on_must_not_be_in_the_future

  attr_accessor :tenant, :created_by
  attr_writer :vehicle_component_change

  delegate :id, :persisted?, to: :vehicle_component_change

  class << self
    def enum_i18n_key
      VehicleComponentChange.model_name.i18n_key
    end

    def for_change(change)
      form = new(tenant: change.tenant, **change.slice(*PERMITTED_ATTRIBUTES).symbolize_keys)
      form.vehicle_component_change = change
      form
    end
  end

  def vehicle_component_change
    @vehicle_component_change ||= tenant.vehicle_component_changes.new(created_by:)
  end

  def suggested_interval_km
    last_interval_km || VehicleComponentChange.default_interval_km(component_type)
  end

  def plates
    tenant.atua_vehicles.active.own_tractors.distinct.order(:plate).pluck(:plate)
  end

  def submit
    vehicle_component_change.update!(plate:, component_type:, changed_on:, odometer_km:, interval_km:, notes:, odometer_review: false)
  end

  private

  def vehicle
    @vehicle ||= tenant.atua_vehicles.active.own_tractors.find_by(plate:) if plate.present?
  end

  def last_interval_km
    return if plate.blank? || component_type.blank?

    tenant.vehicle_component_changes.where(plate:, component_type:).where.not(id: vehicle_component_change.id)
      .order(changed_on: :desc, id: :desc).pick(:interval_km)
  end

  def normalize_fields
    self.plate = Atua::Vehicle.normalize_plate(plate).presence
    self.notes = notes.to_s.strip.presence
    self.interval_km ||= suggested_interval_km
  end

  def plate_must_be_an_own_tractor
    errors.add(:plate, :inclusion) if plate.present? && vehicle.nil?
  end

  def component_must_fit_the_vehicle
    return if vehicle.nil? || component_type.blank?
    return if VehicleComponentChange.components_for(vehicle).include?(component_type.to_sym)

    errors.add(:component_type, :mercedes_only)
  end

  def changed_on_must_not_be_in_the_future
    errors.add(:changed_on, :future) if changed_on.present? && changed_on > Time.zone.today
  end
end
