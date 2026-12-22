module Integrations
  class AccountsController < BaseController
    def edit
      authorize!(:update, :integrations)

      @account_form = form_class.for_tenant(current_tenant)
    end

    def update
      authorize!(:update, :integrations)

      @account_form = form_class.for_tenant(current_tenant)
      @account_form.assign_attributes(account_params)

      if @account_form.save
        redirect_to saved_path, notice: t('.success', integration: t("integrations.names.#{integration_key}"))
      else
        flash.now[:alert] = @account_form.errors.full_messages.to_sentence
        render :edit, status: :unprocessable_content
      end
    end

    private

    def form_class
      raise NotImplementedError
    end

    def integration_key
      raise NotImplementedError
    end

    def saved_path
      integrations_path
    end

    def account_params
      params.expect(form_class.model_name.param_key => form_class.permitted_attributes)
    end
  end
end
