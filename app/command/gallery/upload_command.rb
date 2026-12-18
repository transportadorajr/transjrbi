module Gallery
  class UploadCommand
    DEFAULT_BASENAME = 'file'.freeze

    class << self
      def call(folder:, io:, filename:, content_type:, client:, uploaded_by: nil)
        new(folder:, io:, filename:, content_type:, client:, uploaded_by:).call
      end
    end

    def initialize(folder:, io:, filename:, content_type:, client:, uploaded_by:)
      @folder = folder
      @io = io
      @filename = ActiveStorage::Filename.new(filename.to_s).sanitized
      @content_type = content_type
      @client = client
      @uploaded_by = uploaded_by
    end

    def call
      client.upload(key:, io:, content_type:)
      create_item
    end

    private

    attr_reader :folder, :io, :filename, :content_type, :client, :uploaded_by

    def create_item
      folder.items.create!(tenant: folder.tenant, key:, filename:, content_type:, byte_size: io.size, uploaded_by:)
    rescue ActiveRecord::ActiveRecordError
      client.delete(key:)
      raise
    end

    def key
      @key ||= [folder.path, "#{SecureRandom.uuid}-#{object_name}"].join(Folder::SEPARATOR)
    end

    def object_name
      extension = File.extname(filename).downcase.delete('^a-z0-9.')
      basename = File.basename(filename, File.extname(filename)).parameterize.presence || DEFAULT_BASENAME

      "#{basename}#{extension}"
    end
  end
end
