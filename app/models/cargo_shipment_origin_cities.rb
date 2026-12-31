class CargoShipmentOriginCities
  MINIMUM_SHARE = 0.2

  def initialize(tenant, customers)
    @tenant = tenant
    @customers = customers
  end

  def by_customer_code
    customers.each_with_object({}) do |customer, suggestions|
      place = place_of(customer.city, customer.state)
      city = cities[place]

      suggestions[customer.code] = city.id if city && loads_at?(customer.code, place)
    end
  end

  private

  attr_reader :tenant, :customers

  def loads_at?(customer_code, place)
    documents = documents_by_customer_code[customer_code]
    return true if documents.nil?

    documents.fetch(place, 0).fdiv(documents.values.sum) >= MINIMUM_SHARE
  end

  def cities
    @cities ||= tenant.cities.activated.index_by { |city| place_of(city.name, city.state) }
  end

  def documents_by_customer_code
    @documents_by_customer_code ||= grouped_documents.each_with_object({}) do |((customer_code, city, state), count), documents|
      places = documents[customer_code] ||= Hash.new(0)
      places[place_of(city, state)] += count
    end
  end

  def grouped_documents
    Atua::TransportDocument.active.freights.where(tenant_id: tenant.id, taker_code: customers.map(&:code))
      .group(:taker_code, :origin_city, :origin_state).count
  end

  def place_of(city, state)
    [CustomerGroup.compact(city), state.to_s.strip.upcase]
  end
end
