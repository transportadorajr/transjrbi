class DisciplinaryActionForm < BaseForm
  attribute :employee_id, :integer
  attribute :kind_type, :string
  attribute :occurred_on, :date
  attribute :reason, :string
  attribute :notes, :string
  attribute :suspension_days, :integer
  attribute :suspension_start_on, :date

  before_validation :normalize_fields

  validates :employee, :kind_type, :occurred_on, :reason, presence: true
  validates :kind_type, inclusion: { in: DisciplinaryAction.kind_types.keys }, allow_blank: true
  validates :suspension_days, :suspension_start_on, presence: true, if: :suspension?
  validates :suspension_days, numericality: { only_integer: true, greater_than: 0,
                                              less_than_or_equal_to: DisciplinaryAction::MAX_SUSPENSION_DAYS }, allow_nil: true

  attr_accessor :tenant
  attr_writer :disciplinary_action

  delegate :id, :persisted?, to: :disciplinary_action

  class << self
    def for_disciplinary_action(disciplinary_action)
      form = new(tenant: disciplinary_action.tenant, employee_id: disciplinary_action.employee_id, kind_type: disciplinary_action.kind_type,
                 occurred_on: disciplinary_action.occurred_on, reason: disciplinary_action.reason, notes: disciplinary_action.notes,
                 suspension_days: disciplinary_action.suspension_days, suspension_start_on: disciplinary_action.suspension_start_on)
      form.disciplinary_action = disciplinary_action
      form
    end
  end

  def disciplinary_action
    @disciplinary_action ||= tenant.disciplinary_actions.new
  end

  def employee
    return if employee_id.blank?

    return @employee if @employee&.id == employee_id

    @employee = tenant.employees.find_by(id: employee_id)
  end

  def available_employees
    tenant.employees.activated.or(tenant.employees.where(id: employee_id)).order(:name)
  end

  def suspension?
    kind_type == 'suspension'
  end

  def submit
    disciplinary_action.update!(employee:, kind_type:, occurred_on:, reason:, notes:, suspension_days:, suspension_start_on:)
  end

  private

  def normalize_fields
    self.reason = reason.to_s.strip.presence
    self.notes = notes.to_s.strip.presence
    return if suspension?

    self.suspension_days = nil
    self.suspension_start_on = nil
  end
end
