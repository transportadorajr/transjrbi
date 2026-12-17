require 'aws-sdk-s3'

module R2
  class Client
    ENDPOINT = 'https://%<account_id>s.r2.cloudflarestorage.com'.freeze
    REGION = 'auto'.freeze
    URL_EXPIRATION = 15.minutes
    CHECKSUM_MODE = 'when_required'.freeze
    ERRORS = [Aws::Errors::ServiceError, Seahorse::Client::NetworkingError].freeze

    class << self
      def for(tenant)
        R2.disk? ? DiskClient.new(tenant:) : new(tenant:)
      end
    end

    def initialize(tenant:)
      @tenant = tenant
    end

    def upload(key:, io:, content_type:)
      request(key) { s3.put_object(bucket:, key:, body: io, content_type:) }
      key
    end

    def url(key:, expires_in: URL_EXPIRATION)
      Aws::S3::Presigner.new(client: s3).presigned_url(:get_object, bucket:, key:, expires_in: expires_in.to_i)
    end

    def delete(key:)
      request(key) { s3.delete_object(bucket:, key:) }
      key
    end

    def inspect
      "#<#{self.class.name} tenant_id=#{tenant&.id} credentials=[FILTERED]>"
    end

    private

    attr_reader :tenant

    def account
      @account ||= R2.account(tenant)
    end

    def bucket
      account.bucket
    end

    def s3
      @s3 ||= Aws::S3::Client.new(
        endpoint: format(ENDPOINT, account_id: account.account_id),
        region: REGION,
        access_key_id: R2.access_key_id,
        secret_access_key: R2.secret_access_key,
        force_path_style: true,
        request_checksum_calculation: CHECKSUM_MODE,
        response_checksum_validation: CHECKSUM_MODE,
      )
    end

    def request(key)
      yield
    rescue *ERRORS => e
      raise RequestError, I18n.t('r2.errors.request_failed', key:, reason: e.message)
    end
  end
end
