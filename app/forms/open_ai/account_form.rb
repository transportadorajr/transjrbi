module OpenAi
  class AccountForm < IntegrationAccountForm
    PRICE_ATTRIBUTES = %i[input_token_price output_token_price].freeze
    MODEL_FORMAT = /\A[a-z0-9][a-z0-9.-]*\z/

    attribute :default_model, :string
    attribute :api_key, :string
    attribute :input_token_price, :string
    attribute :output_token_price, :string

    validates :default_model, presence: true
    validates :default_model, format: { with: MODEL_FORMAT }, allow_blank: true
    validate :api_key_must_be_present, :token_prices_must_be_positive, :token_prices_must_come_together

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

      def permitted_attributes
        super + PRICE_ATTRIBUTES
      end

      def for_tenant(tenant)
        super.tap { |form| form.assign_attributes(PRICE_ATTRIBUTES.index_with { |name| format_cents(form.account.public_send(:"#{name}_cents")) }) }
      end
    end

    private

    def plain_values
      super.merge(PRICE_ATTRIBUTES.to_h { |name| [:"#{name}_cents", price_cents(name)] })
    end

    def price_cents(name)
      self.class.parse_cents(public_send(name))
    end

    def token_prices_must_be_positive
      PRICE_ATTRIBUTES.each { |name| errors.add(name, :invalid) if public_send(name).present? && !price_cents(name)&.positive? }
    end

    def token_prices_must_come_together
      missing = PRICE_ATTRIBUTES.select { |name| public_send(name).blank? }

      errors.add(missing.first, :blank) if missing.one?
    end

    def api_key_must_be_present
      return if api_key.present? || account.api_key.present?

      errors.add(:api_key, :blank)
    end
  end
end
