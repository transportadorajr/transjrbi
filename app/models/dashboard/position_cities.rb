module Dashboard
  class PositionCities
    def initialize(tenant)
      @tenant = tenant
    end

    def for(position)
      return if position&.city.nil?

      names = names_by_tracker_key.fetch([TrackerAddress.city_key(position.city), position.state], [])
      names.one? ? names.first : position.city
    end

    private

    attr_reader :tenant

    def names_by_tracker_key
      @names_by_tracker_key ||= tenant.cities.pluck(:name, :state).group_by { |name, state| [TrackerAddress.city_key(name), state] }
        .transform_values { |cities| cities.map(&:first) }
    end
  end
end
