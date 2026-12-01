class EmployeeDismissalForm < BaseForm
  attribute :dismissed_on, :date
  attribute :severance_paid_on, :date

  validates :dismissed_on, presence: true
  validate :dismissed_on_must_follow_admitted_on
  validate :severance_paid_on_must_follow_dismissed_on

  attr_accessor :employee

  class << self
    def for_employee(employee)
      new(employee:, dismissed_on: employee.dismissed_on || Date.current, severance_paid_on: employee.severance_paid_on)
    end
  end

  def persisted?
    true
  end

  def severance_due_on
    dismissed_on && (dismissed_on + Employee::SEVERANCE_PAYMENT_DAYS)
  end

  def submit
    employee.update!(dismissed_on:, severance_paid_on:, activated: false)
  end

  private

  def dismissed_on_must_follow_admitted_on
    return if dismissed_on.blank? || employee.admitted_on.blank? || dismissed_on >= employee.admitted_on

    errors.add(:dismissed_on, :before_admitted_on)
  end

  def severance_paid_on_must_follow_dismissed_on
    return if dismissed_on.blank? || severance_paid_on.blank? || severance_paid_on >= dismissed_on

    errors.add(:severance_paid_on, :before_dismissed_on)
  end
end
