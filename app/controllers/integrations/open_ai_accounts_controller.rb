module Integrations
  class OpenAiAccountsController < AccountsController
    private

    def form_class
      OpenAi::AccountForm
    end

    def integration_key
      :open_ai
    end
  end
end
