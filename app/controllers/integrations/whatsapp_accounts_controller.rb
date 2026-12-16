module Integrations
  class WhatsappAccountsController < AccountsController
    private

    def form_class
      Whatsapp::AccountForm
    end

    def integration_key
      :whatsapp
    end
  end
end
