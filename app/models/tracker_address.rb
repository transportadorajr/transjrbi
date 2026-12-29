module TrackerAddress
  CITY_AND_STATE = /(?:\A|, )(?<city>[^,]+) - (?<state>[A-Z]{2})\z/

  class << self
    def city_and_state(address)
      address.to_s.match(CITY_AND_STATE)&.values_at(:city, :state)
    end

    def city_key(name)
      name.to_s.upcase.gsub(/[^A-Z]/, '')
    end

    def in_city?(address, city, state)
      tracked_city, tracked_state = city_and_state(address)

      tracked_city.present? && tracked_state == state && [city, I18n.transliterate(city.to_s)].any? { |name| city_key(name) == city_key(tracked_city) }
    end
  end
end
