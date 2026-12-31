module Evolution
  class AccountForm < IntegrationAccountForm
    INSTANCE_ATTRIBUTES = %i[instance_name instance_token].freeze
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
        %i[url]
      end

      def secret_attributes
        %i[api_key]
      end

      def permitted_attributes
        super + INSTANCE_ATTRIBUTES
      end

      def for_tenant(tenant)
        super.tap { |form| form.instance_name = Instance.default_for(tenant)&.instance_name }
      end
    end

    def instance
      @instance ||= Instance.find_or_build_default(tenant)
    end

    def stored?(attribute)
      INSTANCE_ATTRIBUTES.include?(attribute) ? instance.public_send(attribute).present? : super
    end

    def submit
      account.transaction do
        super
        save_instance
      end
    end

    private

    def save_instance
      instance.instance_name = instance_name.presence || Instance::DEFAULT_INSTANCE_NAME
      instance.assign_attributes(INSTANCE_STATE.index_with(nil)) if instance.persisted? && instance.instance_name_changed?
      instance.instance_token = instance_token if instance_token.present?

      instance.save!
    end

    def api_key_must_be_present
      errors.add(:api_key, :blank) if api_key.blank? && account.api_key.blank?
    end
  end
end
