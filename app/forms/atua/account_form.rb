module Atua
  class AccountForm < IntegrationAccountForm
    attribute :url, :string
    attribute :username, :string
    attribute :password, :string
    attribute :device_cookie, :string
    attribute :device_hash, :string
    attribute :mailbox_address, :string
    attribute :mailbox_password, :string
    attribute :mailbox_sender, :string

    validates :url, :username, presence: true
    validates :url, format: { with: URL_FORMAT }, allow_blank: true
    validates :mailbox_address, :mailbox_sender, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
    validates :mailbox_sender, presence: true, if: :mailbox?
    validate :password_must_be_present
    validate :mailbox_password_must_be_present, if: :mailbox?

    class << self
      def account_class
        Account
      end

      def plain_attributes
        %i[url username mailbox_address mailbox_sender]
      end

      def secret_attributes
        %i[password device_cookie device_hash mailbox_password]
      end
    end

    def submit
      account.mailbox_password = nil unless mailbox?
      super
    end

    private

    def normalize_fields
      super
      self.mailbox_password = mailbox? ? mailbox_password.gsub(/[[:space:]]/, '') : ''
    end

    def mailbox?
      mailbox_address.present?
    end

    def mailbox_password_must_be_present
      return if mailbox_password.present? || (account.mailbox_password.present? && account.mailbox_address == mailbox_address)

      errors.add(:mailbox_password, :blank)
    end

    def password_must_be_present
      return if password.present? || account.password.present?

      errors.add(:password, :blank)
    end
  end
end
