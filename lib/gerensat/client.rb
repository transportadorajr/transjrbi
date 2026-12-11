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
    TEMPERATURE_RANGES_PATH = '/temperatura_faixa/listar'.freeze
    TEMPERATURE_RANGE_PATH = '/temperatura_faixa/obter'.freeze
    TEMPERATURE_RANGE_CREATE_PATH = '/temperatura_faixa/adicionar'.freeze
    TEMPERATURE_RANGE_UPDATE_PATH = '/temperatura_faixa/atualizar'.freeze
    TEMPERATURE_RANGE_OPTIONS_PATH = '/temperatura_faixa/combo'.freeze
    TRIPS_PATH = '/viagens/listar'.freeze
    TRIP_PATH = '/viagens/obter'.freeze
    TRIP_TEMPERATURES_PATH = '/viagens/temperatura/lista'.freeze
    TRIP_TEMPERATURE_RANGE_UPDATE_PATH = '/viagens/temperatura/atualizarFaixa'.freeze
    MONITORING_REQUEST_CREATE_PATH = '/viagens/sm/manual'.freeze
    ROUTE_TEMPLATES_PATH = '/viagens/sm/modelos'.freeze
    EVENTS_PATH = '/eventos/listar'.freeze
    VEHICLE_EVENTS_PATH = '/eventos/obter'.freeze
    LAST_POSITIONS_PATH = '/posicoes/ultimas'.freeze
    LAST_POSITION_PATH = '/posicoes/ultima'.freeze
    POSITION_HISTORY_PATH = '/posicoes/historico'.freeze
    VEHICLE_ATTRIBUTES = %i[plate brand_code model_code chassis renavam color year city state contract status notes].freeze
    VEHICLE_REQUIRED_ATTRIBUTES = (VEHICLE_ATTRIBUTES - %i[notes]).freeze
    VEHICLE_UPDATE_ATTRIBUTES = (VEHICLE_ATTRIBUTES - %i[plate]).freeze
    DRIVER_ATTRIBUTES = %i[name cpf mobile password mobile_country_code phone_country_code vehicle_code nationality].freeze
    DRIVER_REQUIRED_ATTRIBUTES = %i[name cpf mobile password mobile_country_code phone_country_code].freeze
    DRIVER_UPDATE_ATTRIBUTES = %i[vehicle_code mobile_country_code mobile password].freeze
    BRAND_ATTRIBUTES = %i[name].freeze
    VEHICLE_MODEL_ATTRIBUTES = %i[brand_code name].freeze
    VEHICLE_MODEL_UPDATE_ATTRIBUTES = %i[name].freeze
    TEMPERATURE_RANGE_ATTRIBUTES = %i[name minimum maximum delay].freeze
    MONITORING_REQUEST_ATTRIBUTES = %i[vehicle_code trailer_plate driver_code route temperature_range_codes goods_type cargo].freeze
    MONITORING_REQUEST_REQUIRED_ATTRIBUTES = %i[vehicle_code driver_code route temperature_range_codes cargo].freeze
    MAXIMUM_TEMPERATURE_SENSORS = 3
    TOKEN_CACHE_KEY = 'gerensat/token'.freeze
    TOKEN_TTL = 6.5.hours
    SUCCESS = 200
    UNAUTHORIZED = 401
    OPEN_TIMEOUT = 10
    READ_TIMEOUT = 30
    EVENTS_READ_TIMEOUT = 180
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

    def temperature_ranges
      TemperatureRange.wrap_many(post(TEMPERATURE_RANGES_PATH)['result'])
    end

    def temperature_range(code)
      TemperatureRange.cast(post(coded_path(TEMPERATURE_RANGE_PATH, code))['result'])
    end

    def create_temperature_range(**attributes)
      write(TEMPERATURE_RANGE_CREATE_PATH, TemperatureRange, attributes, allowed: TEMPERATURE_RANGE_ATTRIBUTES, required: TEMPERATURE_RANGE_ATTRIBUTES)
    end

    def update_temperature_range(code, **attributes)
      path = coded_path(TEMPERATURE_RANGE_UPDATE_PATH, code)
      write(path, TemperatureRange, attributes, allowed: TEMPERATURE_RANGE_ATTRIBUTES, required: TEMPERATURE_RANGE_ATTRIBUTES)
    end

    def temperature_range_options
      Option.wrap_many(post(TEMPERATURE_RANGE_OPTIONS_PATH)['result'])
    end

    def trips
      Trip.wrap_many(post(TRIPS_PATH)['result'])
    end

    def trip(code)
      Trip.cast(Array.wrap(post(coded_path(TRIP_PATH, code))['result']).first)
    end

    def trip_temperatures
      TripTemperature.wrap_many(post(TRIP_TEMPERATURES_PATH)['result'])
    end

    def update_trip_temperature_range(code, temperature_range_code:)
      path = coded_path(TRIP_TEMPERATURE_RANGE_UPDATE_PATH, code)
      write(path, TripTemperatureRange, { code: temperature_range_code }, allowed: %i[code], required: %i[code])
    end

    def create_monitoring_request(**attributes)
      Result.new(post(MONITORING_REQUEST_CREATE_PATH, Entity.serialize(monitoring_request(attributes))))
    end

    def route_templates
      RouteTemplate.wrap_many(post(ROUTE_TEMPLATES_PATH)['result'])
    end

    def events(after: nil)
      path = after.nil? ? EVENTS_PATH : coded_path(EVENTS_PATH, after)
      Event.wrap_many(post(path, read_timeout: EVENTS_READ_TIMEOUT)['result'])
    end

    def vehicle_events(vehicle_code, from:, to:)
      Event.wrap_many(post(VEHICLE_EVENTS_PATH, vehicle_period(vehicle_code, from:, to:))['result'])
    end

    def last_positions(with_trip: false)
      Position.wrap_many(post(LAST_POSITIONS_PATH, position_query(with_trip))['result'])
    end

    def last_position(vehicle_code, with_trip: false)
      path = coded_path(LAST_POSITION_PATH, vehicle_code)
      Position.cast(post(path, position_query(with_trip))['result'].presence)
    end

    def position_history(vehicle_code, from:, to:)
      PositionRecord.wrap_many(post(POSITION_HISTORY_PATH, vehicle_period(vehicle_code, from:, to:))['result'])
    end

    def inspect
      "#<#{self.class.name} url=#{url} password=[FILTERED]>"
    end

    private

    attr_reader :username, :password, :url

    def post(path, body = {}, secrets: [], read_timeout: READ_TIMEOUT)
      trace_id = SecureRandom.uuid
      secrets = secrets.compact_blank.map(&:to_s)
      response = request(path, body, trace_id:, secrets:, read_timeout:, token: cached_token || login(trace_id))

      if response.code.to_i == UNAUTHORIZED
        Rails.cache.delete(TOKEN_CACHE_KEY)
        response = request(path, body, trace_id:, secrets:, read_timeout:, token: login(trace_id), attempt: 2)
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
      check_keywords(attributes, allowed:, required:)

      values = attributes.compact
      raise ArgumentError, 'no attributes to send' if values.empty?

      Entity.serialize(entity_class.new(**values))
    end

    def check_keywords(attributes, allowed:, required: [], prefix: nil)
      unknown = attributes.keys - allowed
      raise ArgumentError, "unknown keywords: #{keyword_names(unknown, prefix)}" if unknown.any?

      missing = required.select { |key| attributes[key].nil? }
      raise ArgumentError, "missing keywords: #{keyword_names(missing, prefix)}" if missing.any?
    end

    def keyword_names(keys, prefix)
      keys.map { |key| [prefix, key].compact.join('.') }.join(', ')
    end

    def vehicle_period(vehicle_code, from:, to:)
      raise ArgumentError, 'from and to take dates' unless from.is_a?(Date) && to.is_a?(Date)
      raise ArgumentError, 'from must not be after to' if from > to

      Entity.serialize(VehiclePeriod.new(vehicle_code: Integer(vehicle_code), from:, to:))
    end

    def position_query(with_trip)
      raise ArgumentError, 'with_trip takes true or false' unless [true, false].include?(with_trip)

      Entity.serialize(PositionQuery.new(with_trip:))
    end

    def monitoring_request(attributes)
      check_keywords(attributes, allowed: MONITORING_REQUEST_ATTRIBUTES, required: MONITORING_REQUEST_REQUIRED_ATTRIBUTES)

      MonitoringRequest.new(
        **attributes.except(:route, :cargo, :temperature_range_codes).compact,
        **temperature_range_codes(attributes[:temperature_range_codes]),
        route: monitoring_route(attributes[:route]),
        cargo: monitoring_cargo(attributes[:cargo]),
      )
    end

    def temperature_range_codes(codes)
      codes = Array(codes)
      unless codes.size.between?(1, MAXIMUM_TEMPERATURE_SENSORS) && codes.none?(&:nil?)
        raise ArgumentError, "temperature_range_codes takes from 1 to #{MAXIMUM_TEMPERATURE_SENSORS} codes"
      end

      codes.each.with_index(1).to_h { |code, sensor| [:"temperature_range#{sensor}_code", code] }
    end

    def monitoring_route(value)
      route = value.is_a?(Route) ? value : entity(Route, route_attributes(value.to_h))
      raise ArgumentError, 'route takes a template_code or markers' if route.template_code.nil? && route.markers.blank?

      check_keywords(route.attributes, allowed: Route.attribute_names, required: %i[duration_seconds distance_meters], prefix: :route) if route.polyline.present?
      route
    end

    def route_attributes(attributes)
      return attributes unless attributes[:markers]

      attributes.merge(markers: Array(attributes[:markers]).map { |marker| entity(Waypoint, marker) })
    end

    def monitoring_cargo(value)
      cargo = entity(Cargo, value)
      check_keywords(cargo.attributes, allowed: Cargo.attribute_names, required: %i[value status], prefix: :cargo)
      cargo
    end

    def entity(entity_class, value)
      return value if value.is_a?(entity_class)

      attributes = value.to_h
      check_keywords(attributes, allowed: entity_class.attribute_names)
      entity_class.new(**attributes.compact)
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

    def request(path, body, trace_id:, token: nil, attempt: 1, secrets: [], read_timeout: READ_TIMEOUT)
      uri = URI("#{url}#{path}")
      http_request = Net::HTTP::Post.new(uri, 'Content-Type' => 'application/json', 'Accept' => 'application/json')
      http_request['Authorization'] = "Bearer #{token}" if token
      http_request.body = body.to_json

      Admin::HttpRequests::RecordCommand.call(:gerensat, http_request, trace_id:, attempt:, secrets: [password, token, *secrets],
                                                                       response_secrets: ->(response) { returned_token(response) }) do
        Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https', open_timeout: OPEN_TIMEOUT, read_timeout:) do |http|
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
