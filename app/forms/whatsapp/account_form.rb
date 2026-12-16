module Whatsapp
  class AccountForm < IntegrationAccountForm
    attribute :url, :string
    attribute :api_token, :string
    attribute :webhook_token, :string
    attribute :admin_token, :string

    validates :url, format: { with: URL_FORMAT }, allow_blank: true
    validate :tokens_must_be_present

    class << self
      def account_class
        Account
      end

      def plain_attributes
        %i[url]
      end

      def secret_attributes
        %i[api_token webhook_token admin_token]
      end
    end

    private

    def tokens_must_be_present
      %i[api_token webhook_token].each do |name|
        errors.add(name, :blank) if public_send(name).blank? && account.public_send(name).blank?
      end
    end
  end
end
