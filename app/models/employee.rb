class Employee < ApplicationRecord
  include Activatable
  include Sortable

  COMPANIES = %i[transjr mme mm_espinola].freeze
  GENDERS = %i[female male].freeze
  WORK_SCHEDULES = %i[five_two not_scheduled].freeze
  SUNDAY_OFF_INTERVAL_DAYS = { 'female' => 15, 'male' => 28 }.freeze
  EXPERIENCE_TOTAL_DAYS = 90
  DEFAULT_FIRST_EXPERIENCE_DAYS = 45
  EXPERIENCE_ENDING_DAYS = 7
  SEVERANCE_PAYMENT_DAYS = 10

  self.ignored_columns += %w[role]

  sortable :name

  time_based_flag :in_cargo_shipments, scheduled: false

  belongs_to :tenant
  belongs_to :driver, optional: true
  belongs_to :workshop_employee, optional: true
  belongs_to :job_position, optional: true

  has_many :medical_certificates, dependent: :restrict_with_error
  has_many :work_schedule_days, dependent: :delete_all
  has_many :vacations, dependent: :delete_all
  has_many :risk_assessments, dependent: :delete_all
  has_many :life_insurances, dependent: :delete_all
  has_many :emergency_contacts, -> { order(:position, :id) }, dependent: :delete_all, inverse_of: :employee
  has_many :time_cards, dependent: :delete_all
  has_many :disciplinary_actions, dependent: :delete_all
  has_many :cargo_shipments, inverse_of: :employee, dependent: :nullify
  has_many :export_shipments, inverse_of: :employee, dependent: :nullify
  has_many :negotiated_cargo_shipments, class_name: 'CargoShipment', foreign_key: :negotiator_id, inverse_of: :negotiator, dependent: :nullify
  has_many :operated_cargo_shipments, class_name: 'CargoShipment', foreign_key: :operator_id, inverse_of: :operator, dependent: :nullify
  has_many :copilot_contacts, class_name: 'Copilot::Contact', dependent: :nullify

  enum :company_type, COMPANIES.index_with(&:to_s), validate: true
  enum :gender_type, GENDERS.index_with(&:to_s), validate: true
  enum :work_schedule_type, WORK_SCHEDULES.index_with(&:to_s), validate: true
  enum :fixed_day_off_type, JobPosition::FIXED_DAYS_OFF.index_with(&:to_s), prefix: :fixed_day_off, validate: { allow_nil: true }

  validates :name, presence: true
  validates :legal_id, uniqueness: { scope: :tenant_id }, allow_nil: true
  validates :driver_id, :workshop_employee_id, uniqueness: true, allow_nil: true

  scope :by_name, ->(name) {
    pattern = "%#{sanitize_sql_like(name)}%"
    where(arel_table[:name].matches(pattern)).or(where(arel_table[:nickname].matches(pattern)))
  }
  scope :by_company_type, ->(company_type) { where(company_type:) }
  scope :by_area_type, ->(area_type) { where(job_position: JobPosition.by_area_type(area_type)) }
  scope :active_drivers, -> { activated.where(dismissed_on: nil).by_area_type(JobPosition.area_types[:driver]) }
  scope :active_shipment_drivers, -> {
    activated.where(dismissed_on: nil).by_area_type(JobPosition.area_types.values_at(:driver, :third_party_driver))
  }
  scope :third_party_drivers, -> { by_area_type(JobPosition.area_types[:third_party_driver]) }
  scope :staff, -> { where(job_position_id: nil).or(where.not(job_position_id: JobPosition.third_party_driver.select(:id))) }
  scope :active_administrative, -> { activated.where(dismissed_on: nil).by_area_type(JobPosition.area_types[:administrative]) }
  scope :cargo_shipment_staff, -> {
    listed = activated.where(dismissed_on: nil).in_cargo_shipments

    listed.exists? ? listed : active_administrative
  }
  scope :with_fixed_sunday_off, -> { where(job_position: JobPosition.by_area_type(JobPosition::FIXED_SUNDAY_OFF_AREAS)) }
  scope :with_fixed_day_off, -> {
    where.not(fixed_day_off_type: nil).or(where(job_position_id: JobPosition.where.not(fixed_day_off_type: nil).select(:id)))
  }
  scope :by_work_schedule_type, ->(work_schedule_type) { where(work_schedule_type:) }
  scope :without_life_insurance, ->(date = Date.current) {
    staff.activated.where.not(id: LifeInsurance.covered_on(date).select(:employee_id))
  }
  scope :without_emergency_contact, -> { where.not(id: EmergencyContact.select(:employee_id)) }
  scope :by_emergency_contact, ->(value) { value == 'missing' ? without_emergency_contact : where(id: EmergencyContact.select(:employee_id)) }
  scope :experience_ending, ->(date = Date.current) {
    first_ending = where(
      'employees.admitted_on + employees.first_experience_days - 1 BETWEEN :from AND :to',
      from: date, to: date + EXPERIENCE_ENDING_DAYS,
    )
    second_ending = where(first_experience_days: ...EXPERIENCE_TOTAL_DAYS)
      .where(admitted_on: (date - (EXPERIENCE_TOTAL_DAYS - 1))..(date + EXPERIENCE_ENDING_DAYS - (EXPERIENCE_TOTAL_DAYS - 1)))

    first_ending.or(second_ending)
  }
  scope :severance_pending, -> { where.not(dismissed_on: nil).where(severance_paid_on: nil) }
  scope :scheduled_in, ->(dates) {
    scheduled = staff.activated.five_two

    scheduled.where(admitted_on: nil).or(scheduled.where(admitted_on: ..dates.last))
  }

  class << self
    def statuses
      {
        I18n.t('employees.status.active') => :active,
        I18n.t('employees.status.inactive') => :deactivated,
      }
    end
  end

  def third_party_driver?
    job_position&.third_party_driver? || false
  end

  def driver_code
    driver&.code
  end

  def job_position_name
    job_position&.name
  end

  def effective_fixed_day_off_type
    fixed_day_off_type || job_position&.fixed_day_off_type
  end

  def fixed_day_off_on(sunday)
    day = effective_fixed_day_off_type
    day && sunday.next_occurring(day.to_sym)
  end

  def sunday_off_interval
    SUNDAY_OFF_INTERVAL_DAYS.fetch(gender_type).days
  end

  def second_experience_days
    EXPERIENCE_TOTAL_DAYS - first_experience_days
  end

  def first_experience_ends_on
    admitted_on && (admitted_on + (first_experience_days - 1))
  end

  def second_experience_ends_on
    return unless admitted_on && second_experience_days.positive?

    admitted_on + (EXPERIENCE_TOTAL_DAYS - 1)
  end

  def experience_status(date = Date.current)
    return unless admitted_on

    date > (second_experience_ends_on || first_experience_ends_on) ? :finished : :in_progress
  end

  def dismissed?
    dismissed_on.present?
  end

  def severance_due_on
    dismissed_on && (dismissed_on + SEVERANCE_PAYMENT_DAYS)
  end

  def severance_status(date = Date.current)
    return unless dismissed?
    return :paid if severance_paid_on

    date > severance_due_on ? :overdue : :pending
  end

  def display_name
    nickname.presence || name
  end

  def whatsapp_contacts
    contacts = tenant.copilot_contacts.activated
    linked = contacts.where(employee_id: id)
    linked = linked.or(contacts.where(driver_id:)) if driver_id

    linked.preload(:employee, driver: :employee).order(:id).select(&:data_access?)
  end
end

# == Schema Information
#
# Table name: employees
#
#  id                    :bigint           not null, primary key
#  activated_at          :datetime
#  admitted_on           :date
#  born_on               :date
#  company_type          :enum             not null
#  cost_center           :string
#  dismissed_on          :date
#  first_experience_days :integer          default(45), not null
#  fixed_day_off_type    :enum
#  gender_type           :enum             not null
#  in_cargo_shipments_at :datetime
#  name                  :string           not null
#  nickname              :string
#  registration          :string
#  severance_paid_on     :date
#  work_schedule_type    :enum             default("five_two"), not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  driver_id             :bigint
#  job_position_id       :bigint
#  legal_id              :string
#  tenant_id             :bigint           not null
#  workshop_employee_id  :bigint
#
# Indexes
#
#  index_employees_on_driver_id               (driver_id) UNIQUE
#  index_employees_on_job_position_id         (job_position_id)
#  index_employees_on_tenant_id               (tenant_id)
#  index_employees_on_tenant_id_and_legal_id  (tenant_id,legal_id) UNIQUE
#  index_employees_on_workshop_employee_id    (workshop_employee_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (driver_id => drivers.id)
#  fk_rails_...  (job_position_id => job_positions.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (workshop_employee_id => workshop_employees.id)
#
