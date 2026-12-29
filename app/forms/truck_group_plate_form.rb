class TruckGroupPlateForm < BaseForm
  PLATE_FORMAT = /\A[A-Z]{3}\d[A-Z0-9]\d{2}\z/
  PERMITTED_ATTRIBUTES = %i[id plate started_on ended_on].freeze

  attribute :id, :integer
  attribute :plate, :string
  attribute :started_on, :date
  attribute :ended_on, :date

  before_validation :normalize_fields

  validates :plate, presence: true
  validates :plate, format: { with: PLATE_FORMAT }, allow_blank: true
  validates :ended_on, comparison: { greater_than_or_equal_to: :started_on, message: :before_start }, allow_nil: true, if: :started_on
  validate :dates_must_not_be_future

  class << self
    def for_plate_period(plate_period)
      new(**plate_period.slice(*PERMITTED_ATTRIBUTES).symbolize_keys)
    end
  end

  def plate_period
    TruckGroupPlate.new(**period_attributes)
  end

  def period_attributes
    { plate:, started_on:, ended_on: }
  end

  private

  def normalize_fields
    self.plate = Atua::TransportDocument.normalize_plate(plate)
  end

  def dates_must_not_be_future
    { started_on:, ended_on: }.each do |attribute, date|
      errors.add(attribute, :future) if date&.future?
    end
  end
end
