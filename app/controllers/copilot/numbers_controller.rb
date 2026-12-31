module Copilot
  class NumbersController < BaseController
    has_scope :by_name, as: :name
    has_scope :by_mode_type, as: :mode_type
    has_scope :by_status, as: :status

    before_action :set_instance, only: %i[edit update activate deactivate make_default]

    def index
      authorize!(:read, :copilot_connection)

      instances = current_tenant.evolution_instances
      counted_instances = apply_scopes(instances, params.except(:status))

      @account = current_tenant.evolution_account
      @instances = listing_page(apply_sort(apply_scopes(instances), :name, :id))
      @total_count = counted_instances.count
      @active_count = counted_instances.activated.count
      @inactive_count = counted_instances.not_activated.count
    end

    def new
      authorize!(:create, :copilot_connection)

      @instance_form = Evolution::InstanceForm.new(tenant: current_tenant)
    end

    def edit
      authorize!(:update, :copilot_connection)

      @instance_form = Evolution::InstanceForm.for_instance(@instance)
    end

    def create
      authorize!(:create, :copilot_connection)

      @instance_form = Evolution::InstanceForm.new(tenant: current_tenant, **instance_params)

      if @instance_form.save
        redirect_to copilot_numbers_path, notice: t('.success')
      else
        flash.now[:alert] = @instance_form.errors.full_messages.to_sentence
        render :new, status: :unprocessable_content
      end
    end

    def update
      authorize!(:update, :copilot_connection)

      @instance_form = Evolution::InstanceForm.for_instance(@instance)
      @instance_form.assign_attributes(instance_params)

      if @instance_form.save
        redirect_to copilot_numbers_path, notice: t('.success')
      else
        flash.now[:alert] = @instance_form.errors.full_messages.to_sentence
        render :edit, status: :unprocessable_content
      end
    end

    def activate
      authorize!(:update, :copilot_connection)

      @instance.update!(activated: true)

      redirect_to copilot_numbers_path, notice: t('.success'), status: :see_other
    end

    def deactivate
      authorize!(:update, :copilot_connection)

      redirect_with_result(Evolution::DeactivateInstanceCommand.call(@instance))
    rescue Whatsapp::ConfigurationError => e
      redirect_to copilot_numbers_path, alert: e.message, status: :see_other
    rescue Whatsapp::Error => e
      Rails.error.report(e)

      redirect_to copilot_numbers_path, alert: t('.failure'), status: :see_other
    end

    def make_default
      authorize!(:update, :copilot_connection)

      redirect_with_result(Evolution::ChangeDefaultInstanceCommand.call(@instance))
    end

    private

    def set_instance
      @instance = current_tenant.evolution_instances.find(params.expect(:id))
    end

    def redirect_with_result(result)
      message = result ? { notice: t('.success') } : { alert: @instance.errors.full_messages.to_sentence }

      redirect_to copilot_numbers_path, **message, status: :see_other
    end

    def instance_params
      params.expect(evolution_instance: %i[name mode_type instance_name instance_token])
    end
  end
end
