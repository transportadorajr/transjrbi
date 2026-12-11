class Resource < ApplicationRecord
  include Activatable
  include Sortable

  SLUG_FORMAT = /\A[a-z][a-z0-9_]*\z/

  sortable :name

  belongs_to :resource_group, optional: true

  has_many :accesses, dependent: :restrict_with_error

  scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }
  scope :by_slug, ->(slug) { where(arel_table[:slug].matches("%#{sanitize_sql_like(slug)}%")) }
  scope :by_resource_group, ->(resource_group_id) { where(resource_group_id:) }

  class << self
    def statuses
      {
        I18n.t('admin.resources.index.active') => :active,
        I18n.t('admin.resources.index.deactivated') => :deactivated,
      }
    end

    def grouped
      ResourceGroup.arrange(preload(:resource_group), &:itself)
    end
  end

  def translated_name
    translation_key = "resource_names.#{slug}"

    return I18n.t(translation_key) if I18n.exists?(translation_key)

    name
  end
end

# == Schema Information
#
# Table name: resources
#
#  id                :bigint           not null, primary key
#  activated_at      :datetime
#  description       :text
#  name              :string           not null
#  slug              :string           not null
#  writable          :boolean          default(TRUE), not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  resource_group_id :bigint
#
# Indexes
#
#  index_resources_on_resource_group_id  (resource_group_id)
#  index_resources_on_slug               (slug) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (resource_group_id => resource_groups.id)
#
