module Employees
  class DismissalsController < BaseController
    include HrFeature

    before_action :set_employee

    def edit
      authorize!(:update, :employees)

      @dismissal_form = EmployeeDismissalForm.for_employee(@employee)
      render formats: :turbo_stream
    end

    def update
      authorize!(:update, :employees)

      @dismissal_form = EmployeeDismissalForm.new(employee: @employee, **dismissal_params)

      if @dismissal_form.save
        redirect_to employee_path(@employee), notice: t('.success'), status: :see_other
      else
        render formats: :turbo_stream, status: :unprocessable_content
      end
    end

    private

    def set_employee
      @employee = current_tenant.employees.find(params.expect(:employee_id))
    end

    def dismissal_params
      params.expect(employee_dismissal: %i[dismissed_on severance_paid_on])
    end
  end
end
