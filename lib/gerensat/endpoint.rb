module Gerensat
  class Endpoint < Data.define(:key, :group, :path, :parameters, :request, :response)
    CATALOG_PATH = Rails.root.join('lib/gerensat/endpoints.yml')
    AUTHENTICATION_GROUP = :authentication
    GROUPS = %i[vehicles drivers brands vehicle_models temperature_ranges events trips positions].freeze
    HTTP_METHOD = 'POST'.freeze
    RESPONSE_FORMAT = { status: true, result: {}, id: 1 }.freeze
    PATH_PARAMETERS = %r{(/\{[^/]+\})+\z}

    Parameter = Data.define(:name, :location, :type, :required) do
      def required?
        required
      end
    end

    class << self
      def all
        @all ||= YAML.load_file(CATALOG_PATH).map { |entry| build(entry) }.freeze
      end

      def find(key)
        all.find { |endpoint| endpoint.key == key.to_sym }
      end

      def authentication
        all.find { |endpoint| endpoint.group == AUTHENTICATION_GROUP }
      end

      def grouped
        endpoints = all.group_by(&:group)
        GROUPS.index_with { |group| endpoints.fetch(group, []) }
      end

      private

      def build(entry)
        new(
          key: entry.fetch('key').to_sym,
          group: entry.fetch('group').to_sym,
          path: entry.fetch('path'),
          parameters: entry.fetch('parameters').map { |parameter| build_parameter(parameter) },
          request: entry.fetch('request'),
          response: entry.fetch('response'),
        )
      end

      def build_parameter(parameter)
        Parameter.new(name: parameter.fetch('name'), location: parameter.fetch('in').to_sym, type: parameter.fetch('type').to_sym,
                      required: parameter.fetch('required'))
      end
    end

    def http_method
      HTTP_METHOD
    end

    def base_path
      path.sub(PATH_PARAMETERS, '')
    end

    def request_example
      JSON.pretty_generate(request)
    end

    def response_example
      JSON.pretty_generate(response)
    end

    def description
      I18n.t(key, scope: 'gerensat_docs.endpoints')
    end

    def dom_id
      "gerensat-endpoint-#{key.to_s.dasherize}"
    end

    def executable?
      Gerensat::ExecuteEndpointCommand.executable?(key)
    end
  end
end
