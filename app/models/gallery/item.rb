module Gallery
  class Item < ApplicationRecord
    PREVIEWABLE_CONTENT_TYPES = %w[image/jpeg image/png image/webp image/gif].freeze
    PDF_CONTENT_TYPE = 'application/pdf'.freeze

    paginates_per 12

    belongs_to :tenant
    belongs_to :folder, class_name: 'Gallery::Folder', inverse_of: :items
    belongs_to :uploaded_by, class_name: 'User', optional: true

    validates :key, :filename, :content_type, :byte_size, presence: true
    validates :key, uniqueness: true
    validates :byte_size, numericality: { greater_than: 0 }, allow_nil: true
    validate :folder_must_belong_to_tenant

    scope :ordered, -> { order(created_at: :desc, id: :desc) }

    def previewable?
      PREVIEWABLE_CONTENT_TYPES.include?(content_type)
    end

    def pdf?
      content_type == PDF_CONTENT_TYPE
    end

    def viewable?
      previewable? || pdf?
    end

    def confirmation_name
      filename
    end

    private

    def folder_must_belong_to_tenant
      errors.add(:folder, :invalid) if folder && folder.tenant_id != tenant_id
    end
  end
end

# == Schema Information
#
# Table name: gallery_items
#
#  id             :bigint           not null, primary key
#  byte_size      :bigint           not null
#  content_type   :string           not null
#  filename       :string           not null
#  key            :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  folder_id      :bigint           not null
#  tenant_id      :bigint           not null
#  uploaded_by_id :bigint
#
# Indexes
#
#  index_gallery_items_on_folder_id       (folder_id)
#  index_gallery_items_on_key             (key) UNIQUE
#  index_gallery_items_on_tenant_id       (tenant_id)
#  index_gallery_items_on_uploaded_by_id  (uploaded_by_id)
#
# Foreign Keys
#
#  fk_rails_...  (folder_id => gallery_folders.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (uploaded_by_id => users.id)
#
