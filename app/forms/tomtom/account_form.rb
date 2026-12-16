module Tomtom
  class AccountForm < IntegrationAccountForm
    attribute :api_key, :string

    validate :api_key_must_be_present

    class << self
      def account_class
        Account
      end

      def secret_attributes
        %i[api_key]
      end
    end

    private

    def api_key_must_be_present
      return if api_key.present? || account.api_key.present?

      errors.add(:api_key, :blank)
    end
  end
end
