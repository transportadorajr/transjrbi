module Integrations
  class EvolutionAccountsController < AccountsController
    private

    def form_class
      Evolution::AccountForm
    end

    def integration_key
      :evolution
    end

    def saved_path
      edit_integrations_evolution_account_path
    end
  end
end
