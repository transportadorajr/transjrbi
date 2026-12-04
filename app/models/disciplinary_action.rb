class DisciplinaryAction < ApplicationRecord
  include Sortable
  include Exportable

  KINDS = %i[verbal_warning written_warning suspension].freeze
  MAX_SUSPENSION_DAYS = 30

  sortable :employee_name, -> { sort_text(Employee.arel_table[:name]) }
  sortable :occurred_on, -> { arel_table[:occurred_on] }

  export_field(:employee) { |disciplinary_action| disciplinary_action.employee.name }
  export_field(:suspension_end_on, :date, &:suspension_end_on)

  belongs_to :tenant
  belongs_to :employee

  enum :kind_type, KINDS.index_with(&:to_s), validate: true

  validates :occurred_on, :reason, presence: true
  validates :suspension_days, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_SUSPENSION_DAYS },
                              allow_nil: true

  scope :by_name, ->(name) { joins(:employee).merge(Employee.by_name(name)) }
  scope :by_company_type, ->(company_type) { joins(:employee).merge(Employee.by_company_type(company_type)) }
  scope :by_kind_type, ->(kind_type) { where(kind_type:) }
  scope :by_period_start, ->(date) { where(occurred_on: date..) }
  scope :by_period_end, ->(date) { where(occurred_on: ..date) }
  scope :suspensions_overlapping, ->(dates) {
    suspension.where(suspension_start_on: ..dates.last).where('disciplinary_actions.suspension_start_on + disciplinary_actions.suspension_days > ?', dates.first)
  }

  class << self
    def counts_by_kind
      group(:kind_type).count.then { |counts| KINDS.index_with { |kind| counts.fetch(kind.to_s, 0) } }
    end
  end

  def suspension_end_on
    return unless suspension? && suspension_start_on && suspension_days

    suspension_start_on + suspension_days - 1
  end

  def suspension_dates
    end_on = suspension_end_on
    end_on ? (suspension_start_on..end_on) : []
  end
end

# == Schema Information
#
# Table name: disciplinary_actions
#
#  id                  :bigint           not null, primary key
#  kind_type           :enum             not null
#  notes               :text
#  occurred_on         :date             not null
#  reason              :text             not null
#  suspension_days     :integer
#  suspension_start_on :date
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  employee_id         :bigint           not null
#  tenant_id           :bigint           not null
#
# Indexes
#
#  index_disciplinary_actions_on_employee_id                (employee_id)
#  index_disciplinary_actions_on_tenant_id                  (tenant_id)
#  index_disciplinary_actions_on_tenant_id_and_occurred_on  (tenant_id,occurred_on)
#
# Foreign Keys
#
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
