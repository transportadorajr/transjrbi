require 'net/http'

module RiverWhatsapp
  class BaseClient
    SUCCESS = (200..299)
    UNAUTHORIZED = 401
    UNAVAILABLE = [500, 502, 503].freeze
    OPEN_TIMEOUT = 10
    READ_TIMEOUT = 30
    CONNECTION_ERRORS = [Net::OpenTimeout, Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH, SocketError].freeze
    NETWORK_ERRORS = [Timeout::Error, Errno::ECONNRESET, Errno::ETIMEDOUT, Errno::EPIPE, EOFError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse].freeze

    def initialize(api_token:, url:)
      @api_token = api_token
      @url = url
    end

    def inspect
      "#<#{self.class.name} url=#{url} api_token=[FILTERED]>"
    end

    private

    attr_reader :api_token, :url

    def request(http_method, path, body: nil, response_secret: nil)
      uri = URI("#{url}#{path}")
      http_request = http_method.new(uri, 'Content-Type' => 'application/json', 'Accept' => 'application/json', 'Authorization' => "Bearer #{api_token}")
      http_request.body = body.to_json if body

      payload(perform(uri, http_request, response_secret), path)
    rescue *CONNECTION_ERRORS => e
      raise Whatsapp::UnavailableError, I18n.t('whatsapp.errors.request_failed', path:, reason: e.message)
    rescue Net::ReadTimeout => e
      raise Whatsapp::UnknownDeliveryError, I18n.t('whatsapp.errors.request_failed', path:, reason: e.message)
    rescue *NETWORK_ERRORS => e
      raise Whatsapp::RequestError, I18n.t('whatsapp.errors.request_failed', path:, reason: e.message)
    end

    def perform(uri, http_request, response_secret)
      Admin::HttpRequests::RecordCommand.call(:whatsapp, http_request, secrets:, response_secrets: ->(response) { parse(response)[response_secret] }) do
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
          http.request(http_request)
        end
      end
    end

    def secrets
      [api_token]
    end

    def payload(response, path)
      status = response.code.to_i
      payload = parse(response)
      return payload if SUCCESS.cover?(status)
      raise Whatsapp::AuthenticationError.new(I18n.t('whatsapp.errors.unauthorized'), status:) if status == UNAUTHORIZED

      error_class = UNAVAILABLE.include?(status) ? Whatsapp::UnavailableError : Whatsapp::RequestError
      message = payload['detail'].presence || payload['error'].presence || '-'
      raise error_class.new(I18n.t('whatsapp.errors.rejected', path:, status:, message:), status:)
    end

    def parse(response)
      payload = JSON.parse(response.body.to_s)
      payload.is_a?(Hash) ? payload : {}
    rescue JSON::ParserError
      {}
    end
  end
end
