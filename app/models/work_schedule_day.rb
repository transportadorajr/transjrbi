class WorkScheduleDay < ApplicationRecord
  include SameTenant

  KINDS = %i[day_off leave].freeze
  LEAVE_REASONS = %i[medical_appointment medical_certificate].freeze

  belongs_to :tenant
  belongs_to :employee
  belongs_to :city, optional: true
  belongs_to :medical_certificate, optional: true

  enum :kind_type, KINDS.index_with(&:to_s), validate: true
  enum :leave_reason_type, LEAVE_REASONS.index_with(&:to_s), validate: { allow_nil: true }

  time_based_flag :fixed, scheduled: false

  validates :date, presence: true, uniqueness: { scope: :employee_id }
  validates :leave_reason_type, presence: true, if: :leave?
  validates :leave_reason_type, absence: true, unless: :leave?
  validates :medical_certificate, absence: true, unless: :medical_certificate?
  validates_same_tenant :medical_certificate

  scope :by_period, ->(dates) { where(date: dates) }
  scope :on_sundays, -> { where(Arel.sql('EXTRACT(DOW FROM work_schedule_days.date) = 0')) }

  def certificate_attachments
    medical_certificate&.attachments || Gallery::Item.none
  end

  def last_of_certificate?
    medical_certificate.present? && medical_certificate.work_schedule_days.where.not(id:).none?
  end
end

# == Schema Information
#
# Table name: work_schedule_days
#
#  id                     :bigint           not null, primary key
#  date                   :date             not null
#  fixed_at               :datetime
#  kind_type              :enum             not null
#  leave_reason_type      :enum
#  notes                  :text
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  city_id                :bigint
#  employee_id            :bigint           not null
#  medical_certificate_id :bigint
#  tenant_id              :bigint           not null
#
# Indexes
#
#  index_work_schedule_days_on_city_id                 (city_id)
#  index_work_schedule_days_on_employee_id_and_date    (employee_id,date) UNIQUE
#  index_work_schedule_days_on_medical_certificate_id  (medical_certificate_id)
#  index_work_schedule_days_on_tenant_id               (tenant_id)
#  index_work_schedule_days_on_tenant_id_and_date      (tenant_id,date)
#
# Foreign Keys
#
#  fk_rails_...  (city_id => cities.id) ON DELETE => nullify
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (medical_certificate_id => medical_certificates.id) ON DELETE => nullify
#  fk_rails_...  (tenant_id => tenants.id)
#
