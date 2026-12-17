module Gallery
  class Folder < ApplicationRecord
    SEPARATOR = '/'.freeze

    belongs_to :tenant
    belongs_to :parent, class_name: 'Gallery::Folder', optional: true, inverse_of: :children
    belongs_to :owner, polymorphic: true, optional: true
    has_many :children, class_name: 'Gallery::Folder', foreign_key: :parent_id, inverse_of: :parent, dependent: :restrict_with_error
    has_many :items, class_name: 'Gallery::Item', inverse_of: :folder, dependent: :restrict_with_error

    before_validation :assign_path

    validates :name, :path, presence: true
    validates :name, uniqueness: { scope: %i[tenant_id parent_id] }
    validates :key, uniqueness: { scope: :tenant_id }, allow_nil: true
    validates :owner_id, uniqueness: { scope: :owner_type }, allow_nil: true
    validate :parent_must_belong_to_tenant

    private

    def assign_path
      return if path.present? || name.blank?

      self.path = [parent&.path, name.parameterize].compact.join(SEPARATOR)
    end

    def parent_must_belong_to_tenant
      errors.add(:parent, :invalid) if parent && parent.tenant_id != tenant_id
    end
  end
end

# == Schema Information
#
# Table name: gallery_folders
#
#  id         :bigint           not null, primary key
#  key        :string
#  name       :string           not null
#  owner_type :string
#  path       :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  owner_id   :bigint
#  parent_id  :bigint
#  tenant_id  :bigint           not null
#
# Indexes
#
#  index_gallery_folders_on_owner                             (owner_type,owner_id) UNIQUE
#  index_gallery_folders_on_parent_id                         (parent_id)
#  index_gallery_folders_on_tenant_id                         (tenant_id)
#  index_gallery_folders_on_tenant_id_and_key                 (tenant_id,key) UNIQUE
#  index_gallery_folders_on_tenant_id_and_parent_id_and_name  (tenant_id,parent_id,name) UNIQUE NULLS NOT DISTINCT
#
# Foreign Keys
#
#  fk_rails_...  (parent_id => gallery_folders.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
