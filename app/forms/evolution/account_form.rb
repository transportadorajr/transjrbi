module Evolution
  class AccountForm < IntegrationAccountForm
    INSTANCE_STATE = %i[instance_token connection_status_type connection_changed_at connection_lost_at connection_reported_at].freeze

    attribute :url, :string
    attribute :api_key, :string
    attribute :instance_name, :string
    attribute :instance_token, :string

    validates :url, presence: true
    validates :url, format: { with: URL_FORMAT }, allow_blank: true
    validate :api_key_must_be_present

    class << self
      def account_class
        Account
      end

      def plain_attributes
        %i[url instance_name]
      end

      def secret_attributes
        %i[api_key instance_token]
      end
    end

    def submit
      account.assign_attributes(INSTANCE_STATE.index_with(nil)) if instance_changed?

      super
    end

    private

    def plain_values
      super.merge(instance_name: instance_name.presence || ProvisionInstanceCommand::DEFAULT_INSTANCE_NAME)
    end

    def instance_changed?
      account.instance_name.present? && account.instance_name != plain_values[:instance_name]
    end

    def api_key_must_be_present
      errors.add(:api_key, :blank) if api_key.blank? && account.api_key.blank?
    end
  end
end
