class GalleryAttachmentForm < BaseForm
  Upload = Data.define(:io, :filename, :content_type, :byte_size)

  attribute :files, default: -> { [] }

  attr_accessor :uploaded_by

  validates :files, presence: true
  validate :files_must_not_exceed_limit
  validate :files_must_be_allowed

  def files=(value)
    super(Array(value).select { |file| file.respond_to?(:original_filename) })
  end

  def submit
    uploaded = []

    transaction do
      folder = Gallery::FolderForCommand.call(owner)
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

  def owner
    raise NotImplementedError
  end

  def storage_tenant
    raise NotImplementedError
  end

  def stored_files_count
    0
  end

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
    @client ||= R2::Client.for(storage_tenant)
  end

  def uploads
    @uploads ||= files.map do |file|
      Upload.new(io: file, filename: file.original_filename.to_s, content_type: detect_content_type(file), byte_size: file.size)
    end
  end

  def detect_content_type(file)
    Marcel::MimeType.for(file).tap { file.rewind }
  end

  def too_many_files?
    stored_files_count + files.size > self.class::MAX_FILES
  end

  def files_must_not_exceed_limit
    errors.add(:files, :too_many, count: self.class::MAX_FILES) if too_many_files?
  end

  def files_must_be_allowed
    return if too_many_files?

    uploads.each do |upload|
      errors.add(:base, :content_type, filename: upload.filename) unless self.class::ALLOWED_CONTENT_TYPES.include?(upload.content_type)
      next unless upload.byte_size > self.class::MAX_FILE_SIZE

      errors.add(:base, :too_large, filename: upload.filename, size: self.class::MAX_FILE_SIZE / 1.megabyte)
    end
  end
end
