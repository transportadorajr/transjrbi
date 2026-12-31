module Evolution
  class AccountForm < IntegrationAccountForm
    attribute :url, :string
    attribute :api_key, :string

    validates :url, presence: true
    validates :url, format: { with: URL_FORMAT }, allow_blank: true
    validate :api_key_must_be_present

    class << self
      def account_class
        Account
      end

      def plain_attributes
        %i[url]
      end

      def secret_attributes
        %i[api_key]
      end
    end

    def submit
      account.transaction do
        super
        Instance.find_or_build_default(tenant).save!
      end
    end

    private

    def api_key_must_be_present
      errors.add(:api_key, :blank) if api_key.blank? && account.api_key.blank?
    end
  end
end
