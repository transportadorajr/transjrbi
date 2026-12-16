module Integrations
  class AtuaAccountsController < AccountsController
    private

    def form_class
      Atua::AccountForm
    end

    def integration_key
      :atua
    end
  end
end
