module VehicleComponentChanges
  class BackfillCommand
    DEFAULTS_PATH = Rails.root.join('config/oil_changes.yml')

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      ImportCommand.call(tenant, rows)
    end

    private

    attr_reader :tenant

    def rows
      YAML.load_file(DEFAULTS_PATH).map do |row|
        row.symbolize_keys.merge(changed_on: Date.iso8601(row['changed_on']))
      end
    end
  end
end
