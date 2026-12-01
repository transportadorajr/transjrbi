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

  class << self
    def counts_by_kind
      group(:kind_type).count.then { |counts| KINDS.index_with { |kind| counts.fetch(kind.to_s, 0) } }
    end
  end

  def suspension_end_on
    return unless suspension? && suspension_start_on && suspension_days

    suspension_start_on + suspension_days - 1
  end
end
