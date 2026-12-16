module Integrations
  class TomtomAccountsController < AccountsController
    private

    def form_class
      Tomtom::AccountForm
    end

    def integration_key
      :tomtom
    end
  end
end
