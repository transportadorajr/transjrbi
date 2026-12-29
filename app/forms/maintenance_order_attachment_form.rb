class MaintenanceOrderAttachmentForm < GalleryAttachmentForm
  ALLOWED_CONTENT_TYPES = %w[image/jpeg image/png image/webp image/heic image/heif application/pdf].freeze
  ACCEPT = 'image/*,application/pdf'.freeze
  MAX_FILE_SIZE = 20.megabytes
  MAX_FILES = 10

  attr_accessor :maintenance_order

  validate :order_must_accept_attachments

  private

  def owner
    maintenance_order
  end

  def storage_tenant
    maintenance_order.tenant
  end

  def order_must_accept_attachments
    return if maintenance_order&.editable?

    errors.add(:base, :not_attachable)
  end
end
