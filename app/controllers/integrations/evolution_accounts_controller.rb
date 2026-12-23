module Integrations
  class EvolutionAccountsController < AccountsController
    private

    def form_class
      Evolution::AccountForm
    end

    def integration_key
      :evolution
    end
  end
end
