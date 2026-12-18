class VehicleOwnership
  THIRD_PARTY_OWNERSHIPS = %w[Terceiro Agregado].freeze

  class << self
    def for(tenant)
      vehicles = tenant.atua_vehicles.where.not(plate: [nil, '']).where.not(ownership: [nil, '']).pluck(:plate, :ownership)

      new(vehicles: vehicles.to_h { |plate, ownership| [normalize(plate), ownership] }, own_fleet_plates: tenant.own_fleet&.plates.to_a)
    end

    def normalize(plate)
      Atua::TransportDocument.normalize_plate(plate)
    end
  end

  def initialize(vehicles: {}, own_fleet_plates: [])
    @vehicles = vehicles
    @own_fleet_plates = own_fleet_plates
  end

  def known?
    vehicles.any? || own_fleet_plates.any?
  end

  def third_party?(plate, ownership = nil)
    normalized = self.class.normalize(plate)
    return false if normalized.blank? || OwnFleet::INTERNATIONAL_BILLING_PLATES.include?(normalized)

    known_ownership = ownership.presence || vehicles[normalized]
    return THIRD_PARTY_OWNERSHIPS.include?(known_ownership) if known_ownership

    own_fleet_plates.any? && own_fleet_plates.exclude?(normalized)
  end

  private

  attr_reader :vehicles, :own_fleet_plates
end
