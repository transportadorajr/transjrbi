module R2
  class DiskClient
    URL_PURPOSE = :r2_file
    CONTENT_TYPE_SUFFIX = '.content_type'.freeze

    StoredFile = Data.define(:content, :content_type, :filename)

    class << self
      def verifier
        Rails.application.message_verifier(URL_PURPOSE)
      end

      def find(token, tenant:)
        payload = verifier.verified(token, purpose: URL_PURPOSE)
        return unless payload && payload['tenant_id'] == tenant.id

        path = new(tenant:).path_for(payload['key'])
        StoredFile.new(content: path.binread, content_type: content_type(path), filename: path.basename.to_s) if path.file?
      rescue Error
        nil
      end

      def content_type(path)
        sidecar = Pathname("#{path}#{CONTENT_TYPE_SUFFIX}")
        sidecar.file? ? sidecar.read : Marcel::MimeType.for(path, name: path.basename.to_s)
      end
    end

    def initialize(tenant:)
      @tenant = tenant
    end

    def upload(key:, io:, content_type:)
      path = path_for(key)
      FileUtils.mkdir_p(path.dirname)
      File.binwrite(path, io.read)
      File.write("#{path}#{CONTENT_TYPE_SUFFIX}", content_type)
      key
    end

    def url(key:, expires_in: Client::URL_EXPIRATION)
      path_for(key)
      token = self.class.verifier.generate({ 'tenant_id' => tenant.id, 'key' => key }, expires_in:, purpose: URL_PURPOSE)
      Rails.application.routes.url_helpers.r2_file_path(token)
    end

    def delete(key:)
      path = path_for(key)
      FileUtils.rm_f([path, "#{path}#{CONTENT_TYPE_SUFFIX}"])
      key
    end

    def path_for(key)
      path = root.join(key.to_s).expand_path
      raise RequestError, I18n.t('r2.errors.invalid_key', key:) if key.blank? || !path.to_s.start_with?("#{root}/")

      path
    end

    private

    attr_reader :tenant

    def root
      R2.disk_root.join(tenant.id.to_s).expand_path
    end
  end
end
