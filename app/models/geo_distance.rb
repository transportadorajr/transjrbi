module GeoDistance
  EARTH_RADIUS_KM = 6371
  RADIANS = Math::PI / 180

  class << self
    def km(from, to)
      from_latitude, from_longitude, to_latitude, to_longitude = [from.latitude, from.longitude, to.latitude, to.longitude].map { |degrees| degrees * RADIANS }
      chord = (Math.sin((to_latitude - from_latitude) / 2)**2) +
        (Math.cos(from_latitude) * Math.cos(to_latitude) * (Math.sin((to_longitude - from_longitude) / 2)**2))

      2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt(chord))
    end
  end
end
