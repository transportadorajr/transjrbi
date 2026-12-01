class TimeCard < ApplicationRecord
  include Sortable
  include Exportable

  TOTALS = %i[normal_minutes absence_minutes overtime_50_minutes overtime_100_minutes night_minutes].freeze
  HOURS_FIELDS = TOTALS.index_with { |total| :"#{total.to_s.delete_suffix('_minutes')}_hours" }.freeze

  sortable :employee_name, -> { sort_text(Employee.arel_table[:name]) }

  export_field(:employee) { |time_card| time_card.employee.name }
  export_field(:company_type) { |time_card| time_card.employee.company_type_name }
  HOURS_FIELDS.each { |total, field| export_field(field) { |time_card| hours_text(time_card.public_send(total)) } }

  belongs_to :tenant
  belongs_to :employee

  has_many :days, -> { order(:date) }, class_name: 'TimeCardDay', inverse_of: :time_card, dependent: :delete_all

  validates :start_on, :end_on, presence: true
  validates :start_on, uniqueness: { scope: :employee_id }
  validates(*TOTALS, numericality: { only_integer: true, greater_than_or_equal_to: 0 })
  validate :end_on_must_not_precede_start_on

  scope :overlapping, ->(dates) { where(start_on: ..dates.last, end_on: dates.first..) }
  scope :by_name, ->(name) { joins(:employee).merge(Employee.by_name(name)) }
  scope :by_company_type, ->(company_type) { joins(:employee).merge(Employee.by_company_type(company_type)) }
  scope :by_month, ->(month) { overlapping(Vacation.month_dates(month)) }

  class << self
    def latest_month(relation)
      (relation.maximum(:start_on) || Date.current).strftime('%Y-%m')
    end

    def hours_text(minutes)
      format('%<hours>02d:%<minutes>02d', hours: minutes / 60, minutes: minutes % 60)
    end

    def totals(relation)
      sums = relation.unscope(:order).pick(*TOTALS.map { |total| arel_table[total].sum })
      TOTALS.zip(Array(sums).map(&:to_i)).to_h
    end
  end

  def dates
    start_on..end_on
  end

  private

  def end_on_must_not_precede_start_on
    return if start_on.blank? || end_on.blank? || end_on >= start_on

    errors.add(:end_on, :before_start_on)
  end
end

# == Schema Information
#
# Table name: time_cards
#
#  id                   :bigint           not null, primary key
#  absence_minutes      :integer          default(0), not null
#  end_on               :date             not null
#  night_minutes        :integer          default(0), not null
#  normal_minutes       :integer          default(0), not null
#  overtime_100_minutes :integer          default(0), not null
#  overtime_50_minutes  :integer          default(0), not null
#  start_on             :date             not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  employee_id          :bigint           not null
#  tenant_id            :bigint           not null
#
# Indexes
#
#  index_time_cards_on_employee_id               (employee_id)
#  index_time_cards_on_employee_id_and_start_on  (employee_id,start_on) UNIQUE
#  index_time_cards_on_tenant_id                 (tenant_id)
#  index_time_cards_on_tenant_id_and_start_on    (tenant_id,start_on)
#
# Foreign Keys
#
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
