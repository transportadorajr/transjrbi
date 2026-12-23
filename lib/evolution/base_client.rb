require 'net/http'

module Evolution
  class BaseClient
    SUCCESS = (200..299)
    UNAUTHORIZED = 401
    UNAVAILABLE = [500, 502, 503].freeze
    PHONE = /\d{10,}/
    OPEN_TIMEOUT = 10
    READ_TIMEOUT = 30
    CONNECTION_ERRORS = [Net::OpenTimeout, Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH, SocketError].freeze
    NETWORK_ERRORS = [Timeout::Error, Errno::ECONNRESET, Errno::ETIMEDOUT, Errno::EPIPE, EOFError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse].freeze

    def initialize(api_key:, url:, instance_name:)
      @api_key = api_key
      @url = url
      @instance_name = instance_name
    end

    def inspect
      "#<#{self.class.name} url=#{url} instance_name=#{instance_name} api_key=[FILTERED]>"
    end

    private

    attr_reader :api_key, :url, :instance_name

    def instance_path(action)
      "/#{action}/#{ERB::Util.url_encode(instance_name)}"
    end

    def request(http_method, path, body: nil, response_secrets: [])
      uri = URI("#{url}#{path}")
      http_request = http_method.new(uri, 'Content-Type' => 'application/json', 'Accept' => 'application/json', 'apikey' => api_key)
      http_request.body = body.to_json if body

      payload(perform(uri, http_request, response_secrets), path)
    rescue *CONNECTION_ERRORS => e
      raise Whatsapp::UnavailableError, I18n.t('evolution.errors.request_failed', path:, reason: e.message)
    rescue Net::ReadTimeout => e
      raise Whatsapp::UnknownDeliveryError, I18n.t('evolution.errors.request_failed', path:, reason: e.message)
    rescue *NETWORK_ERRORS => e
      raise Whatsapp::RequestError, I18n.t('evolution.errors.request_failed', path:, reason: e.message)
    end

    def perform(uri, http_request, response_secrets)
      Admin::HttpRequests::RecordCommand.call(:evolution, http_request, secrets:, response_secrets: ->(response) { secret_values(parse(response), response_secrets) }) do
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
          http.request(http_request)
        end
      end
    end

    def secrets
      [api_key]
    end

    def secret_values(payload, paths)
      paths.map { |path| Array(path).reduce(payload) { |value, key| value.is_a?(Hash) ? value[key] : nil } }.grep(String)
    end

    def payload(response, path)
      status = response.code.to_i
      payload = parse(response)
      return payload if SUCCESS.cover?(status)
      raise Whatsapp::AuthenticationError.new(I18n.t('evolution.errors.unauthorized'), status:) if status == UNAUTHORIZED

      error_class = UNAVAILABLE.include?(status) ? Whatsapp::UnavailableError : Whatsapp::RequestError
      raise error_class.new(I18n.t('evolution.errors.rejected', path:, status:, message: error_message(payload)), status:)
    end

    def error_message(payload)
      response = payload['response']
      messages = Array.wrap(response.is_a?(Hash) ? response['message'] : nil).map { |message| message.is_a?(String) ? message : message.to_json }

      (messages.join('; ').presence || payload['error'].presence || '-').to_s.gsub(PHONE, '[FILTERED]')
    end

    def parse(response)
      payload = JSON.parse(response.body.to_s)
      payload.is_a?(Hash) ? payload : {}
    rescue JSON::ParserError
      {}
    end
  end
end
