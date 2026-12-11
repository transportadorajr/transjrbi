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
    VEHICLE_FIELDS = {
      plate: :placa, brand_code: :cod_marca, model_code: :cod_modelo, chassis: :chassi, renavam: :renavam, color: :cor,
      year: :ano, city: :cidade, state: :cod_uf, contract: :contrato, status: :status, notes: :obs
    }.freeze
    VEHICLE_REQUIRED_FIELDS = (VEHICLE_FIELDS.keys - %i[notes]).freeze
    VEHICLE_UPDATE_FIELDS = VEHICLE_FIELDS.except(:plate).freeze
    DRIVER_FIELDS = {
      name: :nome, cpf: :cpf, mobile: :celular, password: :senha, mobile_country_code: :cod_codigo_telefone_pais,
      phone_country_code: :cod_codigo_telefone_pais_fone, vehicle_code: :cod_veiculo, nationality: :nacionalidade
    }.freeze
    DRIVER_REQUIRED_FIELDS = %i[name cpf mobile password mobile_country_code phone_country_code].freeze
    DRIVER_UPDATE_FIELDS = DRIVER_FIELDS.slice(:vehicle_code, :mobile_country_code, :mobile, :password).freeze
    BRAND_FIELDS = { name: :nome }.freeze
    VEHICLE_MODEL_FIELDS = { brand_code: :cod_marca, name: :nome }.freeze
    VEHICLE_MODEL_UPDATE_FIELDS = VEHICLE_MODEL_FIELDS.slice(:name).freeze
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

    def vehicle(code)
      post(coded_path(VEHICLE_PATH, code))['result']
    end

    def create_vehicle(**attributes)
      post(VEHICLE_CREATE_PATH, body(attributes, VEHICLE_FIELDS, required: VEHICLE_REQUIRED_FIELDS))
    end

    def update_vehicle(code, **attributes)
      post(coded_path(VEHICLE_UPDATE_PATH, code), body(attributes, VEHICLE_UPDATE_FIELDS))
    end

    def vehicle_options
      post(VEHICLE_OPTIONS_PATH)['result']
    end

    def drivers
      post(DRIVERS_PATH)['result']
    end

    def create_driver(**attributes)
      post(DRIVER_CREATE_PATH, body(attributes, DRIVER_FIELDS, required: DRIVER_REQUIRED_FIELDS), secrets: [attributes[:password]])
    end

    def update_driver(code, **attributes)
      post(coded_path(DRIVER_UPDATE_PATH, code), body(attributes, DRIVER_UPDATE_FIELDS), secrets: [attributes[:password]])
    end

    def driver_options
      post(DRIVER_OPTIONS_PATH)['result']
    end

    def brands
      post(BRANDS_PATH)['result']
    end

    def create_brand(**attributes)
      post(BRAND_CREATE_PATH, body(attributes, BRAND_FIELDS, required: BRAND_FIELDS.keys))
    end

    def update_brand(code, **attributes)
      post(coded_path(BRAND_UPDATE_PATH, code), body(attributes, BRAND_FIELDS, required: BRAND_FIELDS.keys))
    end

    def brand_options
      post(BRAND_OPTIONS_PATH)['result']
    end

    def vehicle_models(brand_code)
      post(coded_path(VEHICLE_MODELS_PATH, brand_code))['result']
    end

    def vehicle_model(code)
      post(coded_path(VEHICLE_MODEL_PATH, code))['result']
    end

    def create_vehicle_model(**attributes)
      post(VEHICLE_MODEL_CREATE_PATH, body(attributes, VEHICLE_MODEL_FIELDS, required: VEHICLE_MODEL_FIELDS.keys))
    end

    def update_vehicle_model(code, **attributes)
      post(coded_path(VEHICLE_MODEL_UPDATE_PATH, code), body(attributes, VEHICLE_MODEL_UPDATE_FIELDS, required: VEHICLE_MODEL_UPDATE_FIELDS.keys))
    end

    def vehicle_model_options(brand_code)
      post(coded_path(VEHICLE_MODEL_OPTIONS_PATH, brand_code))['result']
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

    def body(attributes, fields, required: [])
      unknown = attributes.keys - fields.keys
      raise ArgumentError, "unknown keywords: #{unknown.join(', ')}" if unknown.any?

      missing = required.select { |key| attributes[key].nil? }
      raise ArgumentError, "missing keywords: #{missing.join(', ')}" if missing.any?

      values = attributes.compact
      raise ArgumentError, 'no attributes to send' if values.empty?

      values.to_h { |key, value| [fields.fetch(key), value] }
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
