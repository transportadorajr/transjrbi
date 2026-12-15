class JobPositionForm < BaseForm
  attribute :name, :string
  attribute :area_type, :string, default: 'administrative'
  attribute :fixed_day_off_type, :string
  attribute :active, :boolean, default: true

  before_validation :normalize_fields

  enum :area_type, JobPosition::AREA_TYPES
  enum :fixed_day_off_type, JobPosition::FIXED_DAYS_OFF

  validates :name, :area_type, presence: true
  validates :area_type, inclusion: { in: JobPosition::AREA_TYPES.map(&:to_s) }, allow_blank: true
  validates :fixed_day_off_type, inclusion: { in: JobPosition::FIXED_DAYS_OFF.map(&:to_s) }, allow_blank: true
  validate :name_must_be_available

  attr_accessor :tenant
  attr_writer :job_position

  delegate :id, :persisted?, to: :job_position

  class << self
    def for_job_position(job_position)
      form = new(
        name: job_position.name, area_type: job_position.area_type, fixed_day_off_type: job_position.fixed_day_off_type,
        active: job_position.activated?, tenant: job_position.tenant
      )
      form.job_position = job_position
      form
    end
  end

  def job_position
    @job_position ||= tenant.job_positions.new
  end

  def submit
    job_position.update!(name:, area_type:, fixed_day_off_type:, activated: active)

    recalculate_fixed_days_off
  end

  private

  def recalculate_fixed_days_off
    return unless job_position.saved_change_to_fixed_day_off_type?

    WorkSchedules::RecalculateFixedDaysOffJob.perform_later(tenant.id)
  end

  def normalize_fields
    self.name = name.to_s.squish.upcase
    self.fixed_day_off_type = fixed_day_off_type.presence
  end

  def name_must_be_available
    return if name.blank?

    other_job_positions = persisted? ? tenant.job_positions.where.not(id: job_position.id) : tenant.job_positions
    errors.add(:name, :taken) if other_job_positions.exists?(name:)
  end
end
