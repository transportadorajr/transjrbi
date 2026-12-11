class ResourceGroup < ApplicationRecord
  include Sortable

  sortable :name

  has_many :resources, dependent: :nullify

  scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }

  validates :name, presence: true, uniqueness: true

  class << self
    def arrange(records)
      records
        .map { |record| [record, yield(record)] }
        .sort_by { |_record, resource| arrangement_key(resource) }
        .chunk_while { |(_, previous), (_, current)| previous.resource_group_id == current.resource_group_id }
        .map { |chunk| [chunk.first.last.resource_group, chunk.map(&:first)] }
    end

    private

    def arrangement_key(resource)
      group_name = resource.resource_group&.name.to_s

      [resource.resource_group ? 0 : 1, I18n.transliterate(group_name).downcase, I18n.transliterate(resource.translated_name).downcase]
    end
  end
end

# == Schema Information
#
# Table name: resource_groups
#
#  id         :bigint           not null, primary key
#  name       :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#
# Indexes
#
#  index_resource_groups_on_name  (name) UNIQUE
#
