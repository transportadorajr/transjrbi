require 'net/http'

module Gerensat
  class Client
    LOGIN_PATH = '/usuario/login'.freeze
    VEHICLES_PATH = '/veiculo/listar'.freeze
    VEHICLE_PATH = '/veiculo/obter'.freeze
    VEHICLE_CREATE_PATH = '/veiculo/adicionar'.freeze
    VEHICLE_UPDATE_PATH = '/veiculo/atualizar'.freeze
    VEHICLE_OPTIONS_PATH = '/veiculo/combo'.freeze
    DRIVERS_PATH = '/motorista/listar'.freeze
    DRIVER_CREATE_PATH = '/motorista/adicionar'.freeze
    DRIVER_UPDATE_PATH = '/motorista/atualizar'.freeze
    DRIVER_OPTIONS_PATH = '/motorista/combo'.freeze
    BRANDS_PATH = '/marca/listar'.freeze
    BRAND_CREATE_PATH = '/marca/adicionar'.freeze
    BRAND_UPDATE_PATH = '/marca/atualizar'.freeze
    BRAND_OPTIONS_PATH = '/marca/combo'.freeze
    VEHICLE_MODELS_PATH = '/modelo/listar'.freeze
    VEHICLE_MODEL_PATH = '/modelo/obter'.freeze
    VEHICLE_MODEL_CREATE_PATH = '/modelo/adicionar'.freeze
    VEHICLE_MODEL_UPDATE_PATH = '/modelo/atualizar'.freeze
    VEHICLE_MODEL_OPTIONS_PATH = '/modelo/combo'.freeze
    VEHICLE_ATTRIBUTES = %i[plate brand_code model_code chassis renavam color year city state contract status notes].freeze
    VEHICLE_REQUIRED_ATTRIBUTES = (VEHICLE_ATTRIBUTES - %i[notes]).freeze
    VEHICLE_UPDATE_ATTRIBUTES = (VEHICLE_ATTRIBUTES - %i[plate]).freeze
    DRIVER_ATTRIBUTES = %i[name cpf mobile password mobile_country_code phone_country_code vehicle_code nationality].freeze
    DRIVER_REQUIRED_ATTRIBUTES = %i[name cpf mobile password mobile_country_code phone_country_code].freeze
    DRIVER_UPDATE_ATTRIBUTES = %i[vehicle_code mobile_country_code mobile password].freeze
    BRAND_ATTRIBUTES = %i[name].freeze
    VEHICLE_MODEL_ATTRIBUTES = %i[brand_code name].freeze
    VEHICLE_MODEL_UPDATE_ATTRIBUTES = %i[name].freeze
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
      Vehicle.wrap_many(post(VEHICLES_PATH)['result'])
    end

    def vehicle(code)
      Vehicle.cast(post(coded_path(VEHICLE_PATH, code))['result'])
    end

    def create_vehicle(**attributes)
      write(VEHICLE_CREATE_PATH, Vehicle, attributes, allowed: VEHICLE_ATTRIBUTES, required: VEHICLE_REQUIRED_ATTRIBUTES)
    end

    def update_vehicle(code, **attributes)
      write(coded_path(VEHICLE_UPDATE_PATH, code), Vehicle, attributes, allowed: VEHICLE_UPDATE_ATTRIBUTES)
    end

    def vehicle_options
      Option.wrap_many(post(VEHICLE_OPTIONS_PATH)['result'])
    end

    def drivers
      Driver.wrap_many(post(DRIVERS_PATH)['result'])
    end

    def create_driver(**attributes)
      write(DRIVER_CREATE_PATH, Driver, attributes, allowed: DRIVER_ATTRIBUTES, required: DRIVER_REQUIRED_ATTRIBUTES, secrets: [attributes[:password]])
    end

    def update_driver(code, **attributes)
      write(coded_path(DRIVER_UPDATE_PATH, code), Driver, attributes, allowed: DRIVER_UPDATE_ATTRIBUTES, secrets: [attributes[:password]])
    end

    def driver_options
      Option.wrap_many(post(DRIVER_OPTIONS_PATH)['result'])
    end

    def brands
      Brand.wrap_many(post(BRANDS_PATH)['result'])
    end

    def create_brand(**attributes)
      write(BRAND_CREATE_PATH, Brand, attributes, allowed: BRAND_ATTRIBUTES, required: BRAND_ATTRIBUTES)
    end

    def update_brand(code, **attributes)
      write(coded_path(BRAND_UPDATE_PATH, code), Brand, attributes, allowed: BRAND_ATTRIBUTES, required: BRAND_ATTRIBUTES)
    end

    def brand_options
      Option.wrap_many(post(BRAND_OPTIONS_PATH)['result'])
    end

    def vehicle_models(brand_code)
      VehicleModel.wrap_many(post(coded_path(VEHICLE_MODELS_PATH, brand_code))['result'])
    end

    def vehicle_model(code)
      VehicleModel.cast(post(coded_path(VEHICLE_MODEL_PATH, code))['result'])
    end

    def create_vehicle_model(**attributes)
      write(VEHICLE_MODEL_CREATE_PATH, VehicleModel, attributes, allowed: VEHICLE_MODEL_ATTRIBUTES, required: VEHICLE_MODEL_ATTRIBUTES)
    end

    def update_vehicle_model(code, **attributes)
      write(coded_path(VEHICLE_MODEL_UPDATE_PATH, code), VehicleModel, attributes, allowed: VEHICLE_MODEL_UPDATE_ATTRIBUTES,
                                                                                   required: VEHICLE_MODEL_UPDATE_ATTRIBUTES)
    end

    def vehicle_model_options(brand_code)
      Option.wrap_many(post(coded_path(VEHICLE_MODEL_OPTIONS_PATH, brand_code))['result'])
    end

    def inspect
      "#<#{self.class.name} url=#{url} password=[FILTERED]>"
    end

    private

    attr_reader :username, :password, :url

    def post(path, body = {}, secrets: [])
      trace_id = SecureRandom.uuid
      secrets = secrets.compact_blank.map(&:to_s)
      response = request(path, body, trace_id:, secrets:, token: cached_token || login(trace_id))

      if response.code.to_i == UNAUTHORIZED
        Rails.cache.delete(TOKEN_CACHE_KEY)
        response = request(path, body, trace_id:, secrets:, token: login(trace_id), attempt: 2)
      end

      payload(response, path)
    end

    def coded_path(path, code)
      "#{path}/#{Integer(code)}"
    end

    def write(path, entity_class, attributes, allowed:, required: [], secrets: [])
      Result.new(post(path, body(entity_class, attributes, allowed:, required:), secrets:))
    end

    def body(entity_class, attributes, allowed:, required: [])
      unknown = attributes.keys - allowed
      raise ArgumentError, "unknown keywords: #{unknown.join(', ')}" if unknown.any?

      missing = required.select { |key| attributes[key].nil? }
      raise ArgumentError, "missing keywords: #{missing.join(', ')}" if missing.any?

      values = attributes.compact
      raise ArgumentError, 'no attributes to send' if values.empty?

      Entity.serialize(entity_class.new(**values))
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

    def request(path, body, trace_id:, token: nil, attempt: 1, secrets: [])
      uri = URI("#{url}#{path}")
      http_request = Net::HTTP::Post.new(uri, 'Content-Type' => 'application/json', 'Accept' => 'application/json')
      http_request['Authorization'] = "Bearer #{token}" if token
      http_request.body = body.to_json

      Admin::HttpRequests::RecordCommand.call(:gerensat, http_request, trace_id:, attempt:, secrets: [password, token, *secrets],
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
