module FreightDocumentFilters
  extend ActiveSupport::Concern

  FILTER_PARAMS = %i[plate driver_code customer_group_id product_group_id product_id macro_region_id truck_group_id].freeze

  included do
    include ProductOptions

    has_scope :by_plate, as: :plate
    has_scope :by_driver, as: :driver_code
    has_scope :by_customer_group, as: :customer_group_id
    has_scope :by_product_group, as: :product_group_id
    has_scope :by_product, as: :product_id
    has_scope :by_origin_macro_region, as: :macro_region_id
  end

  private

  def load_freight_filter_options
    @drivers = current_tenant.atua_transport_documents.drivers
    @customer_groups = current_tenant.customer_groups.activated.order(:name)
    @product_groups = current_tenant.product_groups.groups.activated.order(:name)
    load_product_options
    @macro_regions = current_tenant.macro_regions.order(:name)
    @truck_groups = freight_truck_groups
  end

  def freight_truck_groups
    @freight_truck_groups ||= current_tenant.truck_groups.activated.where(remaining_axles: false).order(:name)
  end

  def filtered_freights(truck_group_id)
    TruckGroupFilter.new(freight_truck_groups, truck_group_id).apply(apply_scopes(current_tenant.billable_freights))
  end

  def freight_filter_items(filter_form)
    freight_filter_chips(filter_form).map { |_attribute, label, value| [label, value] }
  end

  def freight_filter_chips(filter_form)
    FILTER_PARAMS.filter_map do |attribute|
      value = filter_form.public_send(attribute)
      [attribute, filter_form.class.human_attribute_name(attribute), freight_filter_value(attribute, value)] if value.present?
    end
  end

  def freight_filter_value(attribute, value)
    case attribute
    when :customer_group_id then @customer_groups.find_by(id: value)&.name
    when :product_group_id, :product_id then current_tenant.product_groups.find_by(id: value)&.name
    when :driver_code then @drivers.find { it.driver_code == value }&.driver_name
    when :macro_region_id then freight_filter_macro_region_name(value)
    when :truck_group_id then TruckGroupFilter.new(freight_truck_groups, value).name
    end || value.to_s.upcase
  end

  def freight_filter_macro_region_name(value)
    return t('dashboards.freight.none.macro_region') if value == MacroRegion::OTHERS

    @macro_regions.find_by(id: value)&.name
  end
end
