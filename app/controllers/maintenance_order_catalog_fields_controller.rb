class MaintenanceOrderCatalogFieldsController < BaseController
  include MaintenanceFeature

  def show
    authorize!(existing_order? ? :update : :create, :maintenance_orders)

    @item_form = build_item_form
    @item_form.assign_attributes(item_params)
    @item_form.suggest_catalog_values
    @object_name = object_name
  end

  private

  def kind
    params.expect(:kind).to_sym
  end

  def item_form_class
    MaintenanceOrderForm::ITEM_FORMS.fetch(kind)
  end

  def existing_order?
    params[:maintenance_order_id].present?
  end

  def build_item_form
    return item_form_class.new(maintenance_order: MaintenanceOrder.new(tenant: current_tenant)) unless existing_order?

    maintenance_order = current_tenant.maintenance_orders.find(params.expect(:maintenance_order_id))
    return item_form_class.new(maintenance_order:) if params[:item_id].blank?

    item_form_class.for_item(maintenance_order.items.public_send(:"maintenance_order_#{kind}").find_by!(itemizable_id: params.expect(:item_id)))
  end

  def item_params
    existing_order? ? params.expect(item_form_class.model_name.param_key => permitted_attributes) : row_params.values.first
  end

  def object_name
    existing_order? ? item_form_class.model_name.param_key : "maintenance_order[#{kind}_attributes][#{row_params.keys.first}]"
  end

  def row_params
    params.expect(maintenance_order: { "#{kind}_attributes": [permitted_attributes] }).fetch(:"#{kind}_attributes")
  end

  def permitted_attributes
    [:"maintenance_#{kind.to_s.singularize}_id", *item_form_class::CATALOG_ATTRIBUTES]
  end
end
