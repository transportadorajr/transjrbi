class CargoShipmentOriginCity
  MINIMUM_SHARE = 0.2

  def initialize(tenant, customer)
    @tenant = tenant
    @customer = customer
  end

  def suggestion
    return if customer.nil?

    city if city && loads_there?
  end

  private

  attr_reader :tenant, :customer

  def city
    @city ||= tenant.cities.activated.find { |city| place_of(city.name, city.state) == place }
  end

  def loads_there?
    return true if documents_by_place.empty?

    documents_by_place.fetch(place, 0).fdiv(documents_by_place.values.sum) >= MINIMUM_SHARE
  end

  def documents_by_place
    @documents_by_place ||= grouped_documents.each_with_object(Hash.new(0)) do |((city, state), count), documents|
      documents[place_of(city, state)] += count
    end
  end

  def grouped_documents
    Atua::TransportDocument.active.freights.where(tenant_id: tenant.id, taker_code: customer.code).group(:origin_city, :origin_state).count
  end

  def place
    @place ||= place_of(customer.city, customer.state)
  end

  def place_of(city, state)
    [CustomerGroup.compact(city), state.to_s.strip.upcase]
  end
end
