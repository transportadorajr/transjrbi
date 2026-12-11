module Admin
  class ResourceGroupForm < BaseForm
    attribute :name, :string
    attribute :resource_ids, default: -> { [] }

    before_validation :normalize_fields

    validates :name, presence: true
    validate :name_must_be_unique

    attr_writer :resource_group

    delegate :id, :persisted?, to: :resource_group

    class << self
      def for_resource_group(resource_group)
        form = new(name: resource_group.name, resource_ids: resource_group.resource_ids)
        form.resource_group = resource_group
        form
      end
    end

    def resource_group
      @resource_group ||= ResourceGroup.new
    end

    def available_resources
      Resource.order(:name)
    end

    def submit
      transaction do
        resource_group.update!(name:)
        resource_group.resources.where.not(id: resource_ids).update_all(resource_group_id: nil, updated_at: Time.current)
        Resource.where(id: resource_ids).update_all(resource_group_id: resource_group.id, updated_at: Time.current)
      end
    end

    private

    def normalize_fields
      self.name = name.to_s.squish
      self.resource_ids = Array(resource_ids).compact_blank.map(&:to_i).uniq
    end

    def name_must_be_unique
      return if name.blank?

      query = ResourceGroup.where(name:)
      query = query.where.not(id: resource_group.id) if persisted?
      return unless query.exists?

      errors.add(:name, :taken)
    end
  end
end
