class CargoShipmentHistory
  FLAG_ATTRIBUTES = %w[prioritized_at canceled_at].freeze
  MONEY_ATTRIBUTES = %w[freight_rate_cents freight_total_cents].freeze
  DATE_ATTRIBUTES = %w[loading_on delivery_on].freeze
  REFERENCE_ATTRIBUTES = [*CargoShipmentVersion::EMPLOYEE_ATTRIBUTES, 'origin_city_id', 'customer_code'].freeze
  LABEL_SUFFIX = /_(id|at|cents)\z/

  Row = Data.define(:recorded_at, :user_name, :field, :before, :after, :reason)

  def initialize(cargo_shipment, freight: false)
    @cargo_shipment = cargo_shipment
    @freight = freight
  end

  def rows
    @rows ||= cargo_shipment.versions.reorder(created_at: :desc, id: :desc).flat_map { |version| rows_of(version) }
  end

  def changes_of(version, only: nil)
    changes = visible_changes(version)
    changes = changes.slice(*only) if only

    changes.map do |name, values|
      before, after = values.map { |value| display(version, name, value) }
      row(version, CargoShipment.human_attribute_name(name.sub(LABEL_SUFFIX, '')), before, after, version.change_reason_for(name))
    end
  end

  private

  attr_reader :cargo_shipment, :freight

  def rows_of(version)
    return [row(version, I18n.t('cargo_shipments.history.created'))] if version.event == 'create'

    changes_of(version)
  end

  def row(version, field, before = nil, after = nil, reason = nil)
    Row.new(recorded_at: version.created_at, user_name: version.user_name, field:, before:, after:, reason:)
  end

  def visible_changes(version)
    freight ? version.object_changes : version.object_changes.except(*CargoShipment::FREIGHT_COLUMNS)
  end

  def display(version, name, value)
    return I18n.t(value.present? ? :yes : :no, scope: 'cargo_shipments.priorities') if FLAG_ATTRIBUTES.include?(name)
    return if value.blank?
    return version.reference_name(name, value) || value.to_s if REFERENCE_ATTRIBUTES.include?(name)
    return Money.from_cents(value).format if MONEY_ATTRIBUTES.include?(name)
    return I18n.l(Date.iso8601(value)) if DATE_ATTRIBUTES.include?(name)

    display_text(name, value)
  end

  def display_text(name, value)
    case name
    when 'weight_tons' then BaseForm.format_decimal(value.to_d)
    when 'delivery_time' then CargoShipment.delivery_time_label(value)
    when 'freight_rate_type' then I18n.t(value, scope: 'enums.cargo_shipment.freight_rate_type')
    when 'body_type' then value.map { |type| CargoShipment.body_type_name(type) }.join(', ')
    else Array(value).join(', ')
    end
  end
end
