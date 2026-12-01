class TimeCardDay < ApplicationRecord
  include Exportable

  STATUSES = %i[worked absence day_off holiday medical_certificate unrecorded].freeze

  paginates_per 16

  TimeCard::HOURS_FIELDS.each { |total, field| export_field(field) { |day| TimeCard.hours_text(day.public_send(total)) } }

  belongs_to :tenant
  belongs_to :time_card
  belongs_to :employee

  enum :status_type, STATUSES.index_with(&:to_s), validate: true

  validates :date, presence: true, uniqueness: { scope: :employee_id }
  validates(*TimeCard::TOTALS, numericality: { only_integer: true, greater_than_or_equal_to: 0 })

  def manual_punch?(punch)
    manual_punches.include?(punch)
  end
end

# == Schema Information
#
# Table name: time_card_days
#
#  id                   :bigint           not null, primary key
#  absence_minutes      :integer          default(0), not null
#  date                 :date             not null
#  manual_punches       :string           default([]), not null, is an Array
#  night_minutes        :integer          default(0), not null
#  normal_minutes       :integer          default(0), not null
#  overtime_100_minutes :integer          default(0), not null
#  overtime_50_minutes  :integer          default(0), not null
#  punches              :string           default([]), not null, is an Array
#  status_type          :enum             not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  employee_id          :bigint           not null
#  tenant_id            :bigint           not null
#  time_card_id         :bigint           not null
#
# Indexes
#
#  index_time_card_days_on_employee_id_and_date  (employee_id,date) UNIQUE
#  index_time_card_days_on_tenant_id             (tenant_id)
#  index_time_card_days_on_time_card_id          (time_card_id)
#
# Foreign Keys
#
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (time_card_id => time_cards.id) ON DELETE => cascade
#
