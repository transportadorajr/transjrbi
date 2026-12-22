require 'net/http'
require 'openai'

module OpenAi
  class HttpTransport < OpenAI::HTTPClient
    OPEN_TIMEOUT = 10
    CONNECTION_ERRORS = [Net::OpenTimeout, Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH, SocketError].freeze
    NETWORK_ERRORS = [IOError, SystemCallError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::ProtocolError].freeze

    def initialize(secrets:)
      super()
      @secrets = secrets
    end

    def execute(request)
      response = perform(request.url, build_request(request), request.timeout)

      OpenAI::HTTPClient::Response.new(status: response.code.to_i, headers: response.each_header.to_h, body: response.body.to_s)
    rescue *CONNECTION_ERRORS => e
      raise OpenAI::Errors::APIConnectionError.new(url: request.url, message: e.message, request_may_have_been_sent: false)
    rescue Timeout::Error => e
      raise OpenAI::Errors::APITimeoutError.new(url: request.url, message: e.message)
    rescue *NETWORK_ERRORS => e
      raise OpenAI::Errors::APIConnectionError.new(url: request.url, message: e.message)
    end

    def inspect
      "#<#{self.class.name} secrets=[FILTERED]>"
    end

    private

    attr_reader :secrets

    def build_request(request)
      Net::HTTPGenericRequest.new(request.method.to_s.upcase, request.body.present?, true, URI(request.url.to_s)).tap do |http_request|
        request.headers.each { |name, value| http_request[name] = value }
        http_request.body = request.body
      end
    end

    def perform(url, http_request, timeout)
      Admin::HttpRequests::RecordCommand.call(:open_ai, http_request, secrets:) do
        Net::HTTP.start(url.host, url.port, use_ssl: url.scheme == 'https', open_timeout: OPEN_TIMEOUT, read_timeout: timeout, max_retries: 0) do |http|
          http.request(http_request)
        end
      end
    end
  end
end
