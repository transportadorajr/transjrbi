module Atua
  class AccountForm < IntegrationAccountForm
    attribute :url, :string
    attribute :username, :string
    attribute :password, :string
    attribute :device_cookie, :string
    attribute :device_hash, :string

    validates :url, :username, presence: true
    validates :url, format: { with: URL_FORMAT }, allow_blank: true
    validate :password_must_be_present

    class << self
      def account_class
        Account
      end

      def plain_attributes
        %i[url username]
      end

      def secret_attributes
        %i[password device_cookie device_hash]
      end
    end

    private

    def password_must_be_present
      return if password.present? || account.password.present?

      errors.add(:password, :blank)
    end
  end
end
