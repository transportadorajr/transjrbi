module Evolution
  class InstanceForm < BaseForm
    INSTANCE_NAME_FORMAT = /\A[a-z0-9][a-z0-9_-]*\z/i
    CONNECTION_STATE = %i[instance_token connection_status_type connection_changed_at connection_lost_at connection_reported_at
                          health_failed_at health_notified_at].freeze

    attribute :name, :string
    attribute :mode_type, :string, default: 'team'
    attribute :instance_name, :string
    attribute :instance_token, :string

    enum :mode_type, Instance.mode_types.keys

    attr_accessor :tenant
    attr_writer :instance

    before_validation :normalize_fields

    validates :name, :mode_type, presence: true
    validates :instance_name, format: { with: INSTANCE_NAME_FORMAT }, if: :instance_name_changed?
    validate :instance_must_be_valid

    delegate :id, :persisted?, to: :instance

    class << self
      def for_instance(instance)
        form = new(tenant: instance.tenant, name: instance.name, mode_type: instance.mode_type, instance_name: instance.instance_name)
        form.instance = instance
        form
      end

      def enum_i18n_key
        Instance.model_name.i18n_key
      end
    end

    def instance
      @instance ||= tenant.evolution_instances.new
    end

    def stored?(attribute)
      instance.public_send(attribute).present?
    end

    def submit
      instance.save!
    end

    private

    def normalize_fields
      self.name = name.to_s.squish
      self.instance_token = instance_token.to_s.strip
      self.instance_name = instance_name.to_s.strip.presence || instance.instance_name_in_database || available_instance_name
    end

    def available_instance_name
      return if name.blank?

      base = name.parameterize.presence || Instance.model_name.element
      taken = tenant.evolution_instances.pluck(:instance_name)
      return base if taken.exclude?(base)

      (2..).lazy.map { |number| "#{base}-#{number}" }.find { |candidate| taken.exclude?(candidate) }
    end

    def instance_name_changed?
      instance_name.present? && instance_name != instance.instance_name_in_database
    end

    def instance_must_be_valid
      return if errors.any?

      instance.assign_attributes(name:, mode_type:, instance_name:)
      instance.assign_attributes(CONNECTION_STATE.index_with(nil)) if instance.persisted? && instance_name_changed?
      instance.instance_token = instance_token if instance_token.present?
      return if instance.valid?

      instance.errors.each { |error| errors.add(error.attribute, error.type, message: error.message) }
    end
  end
end
