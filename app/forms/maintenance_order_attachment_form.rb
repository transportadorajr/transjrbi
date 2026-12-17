class MaintenanceOrderAttachmentForm < BaseForm
  PERMITTED_ATTRIBUTES = [{ files: [] }].freeze
  ALLOWED_CONTENT_TYPES = %w[image/jpeg image/png image/webp image/heic image/heif application/pdf].freeze
  ACCEPT = 'image/*,application/pdf'.freeze
  MAX_FILE_SIZE = 20.megabytes
  MAX_FILES = 10

  Upload = Data.define(:io, :filename, :content_type, :byte_size)

  attribute :files, default: -> { [] }

  attr_accessor :maintenance_order, :uploaded_by

  validates :files, presence: true
  validate :order_must_accept_attachments
  validate :files_must_not_exceed_limit
  validate :files_must_be_allowed

  def files=(value)
    super(Array(value).select { |file| file.respond_to?(:original_filename) })
  end

  def submit
    uploaded = []

    transaction do
      folder = Gallery::FolderForCommand.call(maintenance_order)
      uploads.each { |upload| uploaded << upload_file(folder, upload) }
    end
  rescue R2::Error => e
    discard(uploaded)
    errors.add(:base, e.message)
  end

  def uploaded_count
    uploads.size
  end

  private

  def upload_file(folder, upload)
    Gallery::UploadCommand.call(folder:, io: upload.io, filename: upload.filename, content_type: upload.content_type,
                                client:, uploaded_by:)
  end

  def discard(items)
    items.each { |item| client.delete(key: item.key) }
  rescue R2::Error
    nil
  end

  def client
    @client ||= R2::Client.for(maintenance_order.tenant)
  end

  def uploads
    @uploads ||= files.map do |file|
      Upload.new(io: file, filename: file.original_filename.to_s, content_type: detect_content_type(file), byte_size: file.size)
    end
  end

  def detect_content_type(file)
    Marcel::MimeType.for(file).tap { file.rewind }
  end

  def order_must_accept_attachments
    return if maintenance_order&.attachable?

    errors.add(:base, :not_attachable)
  end

  def files_must_not_exceed_limit
    errors.add(:files, :too_many, count: MAX_FILES) if files.size > MAX_FILES
  end

  def files_must_be_allowed
    return if files.size > MAX_FILES

    uploads.each do |upload|
      errors.add(:base, :content_type, filename: upload.filename) unless ALLOWED_CONTENT_TYPES.include?(upload.content_type)
      errors.add(:base, :too_large, filename: upload.filename, size: MAX_FILE_SIZE / 1.megabyte) if upload.byte_size > MAX_FILE_SIZE
    end
  end
end
