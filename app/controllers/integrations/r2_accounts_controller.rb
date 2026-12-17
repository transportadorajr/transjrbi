module Integrations
  class R2AccountsController < AccountsController
    private

    def form_class
      R2::AccountForm
    end

    def integration_key
      :r2
    end
  end
end
