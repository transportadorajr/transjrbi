module OpenAi
  class AccountForm < IntegrationAccountForm
    MODEL_FORMAT = /\A[a-z0-9][a-z0-9.-]*\z/

    attribute :default_model, :string
    attribute :api_key, :string

    validates :default_model, presence: true
    validates :default_model, format: { with: MODEL_FORMAT }, allow_blank: true
    validate :api_key_must_be_present

    class << self
      def account_class
        Account
      end

      def plain_attributes
        %i[default_model]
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
