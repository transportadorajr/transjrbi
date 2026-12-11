require 'net/http'

module Gerensat
  class Client
    LOGIN_PATH = '/usuario/login'.freeze
    VEHICLES_PATH = '/veiculo/listar'.freeze
    TOKEN_CACHE_KEY = 'gerensat/token'.freeze
    TOKEN_TTL = 6.5.hours
    SUCCESS = 200
    UNAUTHORIZED = 401
    OPEN_TIMEOUT = 10
    READ_TIMEOUT = 30
    NETWORK_ERRORS = [
      Timeout::Error, Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH, Errno::ENETUNREACH,
      Errno::ETIMEDOUT, EOFError, SocketError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse
    ].freeze

    def initialize(username: Gerensat.username, password: Gerensat.password, url: Gerensat.url)
      @username = username
      @password = password
      @url = url
    end

    def vehicles
      post(VEHICLES_PATH)['result']
    end

    def inspect
      "#<#{self.class.name} url=#{url} password=[FILTERED]>"
    end

    private

    attr_reader :username, :password, :url

    def post(path, body = {})
      trace_id = SecureRandom.uuid
      response = request(path, body, trace_id:, token: cached_token || login(trace_id))

      if response.code.to_i == UNAUTHORIZED
        Rails.cache.delete(TOKEN_CACHE_KEY)
        response = request(path, body, trace_id:, token: login(trace_id), attempt: 2)
      end

      payload(response, path)
    end

    def cached_token
      Rails.cache.read(TOKEN_CACHE_KEY)
    end

    def login(trace_id)
      response = request(LOGIN_PATH, { usuario: username, senha: password }, trace_id:)
      token = returned_token(response) if response.code.to_i == SUCCESS
      raise AuthenticationError.new(I18n.t('gerensat.errors.authentication_failed', status: response.code), status: response.code.to_i) if token.blank?

      Rails.cache.write(TOKEN_CACHE_KEY, token, expires_in: TOKEN_TTL)
      token
    end

    def request(path, body, trace_id:, token: nil, attempt: 1)
      uri = URI("#{url}#{path}")
      http_request = Net::HTTP::Post.new(uri, 'Content-Type' => 'application/json', 'Accept' => 'application/json')
      http_request['Authorization'] = "Bearer #{token}" if token
      http_request.body = body.to_json

      Admin::HttpRequests::RecordCommand.call(:gerensat, http_request, trace_id:, attempt:, secrets: [password, token],
                                                                       response_secrets: ->(response) { returned_token(response) }) do
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
          http.request(http_request)
        end
      end
    rescue *NETWORK_ERRORS => e
      raise RequestError, I18n.t('gerensat.errors.request_failed', path:, reason: e.message)
    end

    def payload(response, path)
      status = response.code.to_i
      raise AuthenticationError.new(I18n.t('gerensat.errors.unauthorized'), status:) if status == UNAUTHORIZED

      payload = parse(response, path)
      return payload if status == SUCCESS && payload['status'] == true

      raise RequestError.new(I18n.t('gerensat.errors.rejected', path:, status:, message: payload['result'].presence || '-'), status:)
    end

    def parse(response, path)
      payload = JSON.parse(response.body.to_s)
      payload.is_a?(Hash) ? payload.transform_keys(&:strip) : {}
    rescue JSON::ParserError => e
      raise RequestError.new(I18n.t('gerensat.errors.request_failed', path:, reason: e.message), status: response.code.to_i)
    end

    def returned_token(response)
      payload = JSON.parse(response.body.to_s)
      payload.dig('result', 'token') if payload.is_a?(Hash) && payload['result'].is_a?(Hash)
    rescue JSON::ParserError
      nil
    end
  end
end
