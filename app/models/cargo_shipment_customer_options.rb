class CargoShipmentCustomerOptions
  Option = Data.define(:code, :label)

  class << self
    def by_city?(customer)
      customer.city.present? && customer.customer_group.present? && customer.customer_group.classified_by_city?
    end

    def name_of(customer)
      return customer.name.presence || customer.trade_name.presence || customer.code.to_s unless by_city?(customer)

      I18n.t('cargo_shipments.form.customer_city', group: customer.customer_group.name,
                                                   city: [customer.city.squish.upcase, customer.state.presence].compact.join('/'))
    end
  end

  def initialize(customers, selected_code: nil)
    @customers = customers
    @selected_code = selected_code
  end

  def rows
    by_city, by_document = customers.preload(:customer_group).partition { |customer| self.class.by_city?(customer) }
    options = by_document.map { |customer| document_option(customer) } + city_options(by_city)

    options.sort_by { |option| [I18n.transliterate(option.label).upcase, option.code] }
  end

  private

  attr_reader :customers, :selected_code

  def document_option(customer)
    Option.new(code: customer.code, label: [self.class.name_of(customer), customer.document].compact_blank.join(' - '))
  end

  def city_options(by_city)
    branches = by_city.group_by { |customer| [customer.customer_group_id, CustomerGroup.compact(customer.city), customer.state] }.values
    counts = document_counts(branches.select(&:many?).flatten)

    branches.map do |same_city|
      customer = same_city.find { |branch| branch.code == selected_code } || same_city.min_by { |branch| [-counts.fetch(branch.code, 0), branch.code] }
      Option.new(code: customer.code, label: self.class.name_of(customer))
    end
  end

  def document_counts(branches)
    return {} if branches.empty?

    Atua::TransportDocument.active.freights.where(tenant_id: branches.first.tenant_id, taker_code: branches.map(&:code)).group(:taker_code).count
  end
end
