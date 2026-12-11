module Atua
  class Vehicle < ApplicationRecord
    include Sortable
    include Importable
    include Exportable

    DRIVER_COLUMNS = [
      'MAX(atua_vehicles.driver_name) AS driver_name',
      'MAX(atua_vehicles.driver_document) AS driver_document',
      'MAX(atua_vehicles.driver_document_digits) AS driver_document_digits',
      'MAX(atua_vehicles.driver_license) AS driver_license',
      'MAX(drivers.display_name) AS display_name',
      'COUNT(*) AS vehicles_count',
      "STRING_AGG(atua_vehicles.plate, ', ' ORDER BY atua_vehicles.plate) AS plates",
    ].freeze
    TRAILER_CATEGORY = 'Carreta'.freeze
    TRACTOR_CATEGORY = 'Caminhão / Cavalo'.freeze
    FLEET_KINDS = { tractor: TRACTOR_CATEGORY, trailer: TRAILER_CATEGORY }.freeze
    OWN_OWNERSHIP = 'Próprio'.freeze
    MERCEDES_BRAND = 'MERCEDES-BENZ'.freeze
    AVAILABILITIES = %i[available in_maintenance].freeze
    DRIVER_JOIN = 'LEFT JOIN drivers ON drivers.tenant_id = atua_vehicles.tenant_id AND drivers.code = atua_vehicles.driver_code'.freeze

    sortable :plate
    sortable :driver_name
    sortable :odometer_km, -> { arel_table[:odometer_km] }

    with_options primary_key: %i[tenant_id plate] do
      has_many :trailer_transport_documents, class_name: 'Atua::TransportDocument', foreign_key: %i[tenant_id trailer_plate],
                                             inverse_of: :trailer
      has_many :manifests, class_name: 'Atua::Manifest', foreign_key: %i[tenant_id plate], inverse_of: :vehicle
    end
    has_many :transport_documents, class_name: 'Atua::TransportDocument', foreign_key: %i[tenant_id vehicle_code],
                                   primary_key: %i[tenant_id code], inverse_of: :vehicle
    has_many :direct_expenses, class_name: 'Atua::Expense', as: :cost_object, inverse_of: :cost_object

    validates :code, presence: true, uniqueness: { scope: :tenant_id }

    scope :by_plate, ->(plate) { where(plate: normalize_plate(plate)) }
    scope :by_category, ->(category) { where(category:) }
    scope :trailers, -> { where(category: TRAILER_CATEGORY) }
    scope :by_ownership, ->(ownership) { where(ownership:) }
    scope :by_driver_name, ->(name) { where(arel_table[:driver_name].matches("%#{sanitize_sql_like(name.to_s.strip)}%")) }
    scope :by_driver_document, ->(document) { where(driver_document_digits: document.to_s.gsub(/\D/, '')) }
    scope :with_transport_documents_in, ->(period) {
      documents = TransportDocument.arel_table
      ownership = documents[:vehicle_code].eq(arel_table[:code]).or(documents[:trailer_plate].eq(arel_table[:plate]))

      where(TransportDocument.active.not_canceled.where(issued_at: period).where(documents[:tenant_id].eq(arel_table[:tenant_id]))
        .where(ownership).arel.exists)
    }
    scope :own_tractors, -> { own_fleet.where(category: TRACTOR_CATEGORY) }
    scope :with_component_changes, -> { where(component_changes.arel.exists) }
    scope :own_fleet, -> { where(ownership: OWN_OWNERSHIP, category: FLEET_KINDS.values).where.not(plate: [nil, '']) }
    scope :in_maintenance, -> { where(pending_maintenance_orders.arel.exists) }
    scope :available, -> { where.not(pending_maintenance_orders.arel.exists) }
    scope :by_fleet_kind, ->(kind) { FLEET_KINDS.key?(kind.to_s.to_sym) ? where(category: FLEET_KINDS[kind.to_s.to_sym]) : all }
    scope :by_availability, ->(availability) { AVAILABILITIES.include?(availability.to_s.to_sym) ? public_send(availability) : all }
    scope :drivers, -> {
      grouped = active.where.not(driver_code: nil).joins(DRIVER_JOIN).group(:tenant_id, :driver_code).select(:tenant_id, :driver_code, *DRIVER_COLUMNS)

      unscope(:where).from(grouped, :atua_vehicles)
    }

    class << self
      def pending_maintenance_orders
        orders = MaintenanceOrder.arel_table

        MaintenanceOrder.pending.where(orders[:tenant_id].eq(arel_table[:tenant_id])).where(orders[:plate].eq(arel_table[:plate]))
      end

      def component_changes
        changes = VehicleComponentChange.arel_table

        VehicleComponentChange.where(changes[:tenant_id].eq(arel_table[:tenant_id])).where(changes[:plate].eq(arel_table[:plate]))
      end

      def in_maintenance_first
        pending_maintenance_orders.arel.exists.desc
      end

      def availabilities
        AVAILABILITIES.index_by { |availability| I18n.t(availability, scope: 'vehicle_availabilities.availabilities') }
      end

      def fleet_kinds
        FLEET_KINDS.keys.index_by { |kind| I18n.t(kind, scope: 'vehicle_availabilities.fleet_kinds') }
      end
    end

    def mercedes?
      brand.to_s.upcase == MERCEDES_BRAND
    end

    def expenses
      Expense.by_vehicle(self)
    end

    def freight_expenses_total
      Money.from_cents(ExpenseAllocation.active.where(transport_document_id: TransportDocument.by_vehicle(self).select(:id)).sum(:amount_cents))
    end
  end
end

# == Schema Information
#
# Table name: atua_vehicles
#
#  id                     :bigint           not null, primary key
#  antt                   :string
#  body                   :string
#  brand                  :string
#  brand_code             :bigint
#  category               :string
#  chassis                :string
#  city                   :string
#  city_code              :bigint
#  code                   :bigint           not null
#  color                  :string
#  data_expires_on        :date
#  driver_code            :bigint
#  driver_document        :string
#  driver_document_digits :string
#  driver_license         :string
#  driver_name            :string
#  driver_whatsapp_at     :datetime
#  high_performance_at    :datetime
#  imported_at            :datetime         not null
#  manufacture_year       :integer
#  model                  :string
#  model_year             :integer
#  odometer_km            :integer
#  odometer_updated_at    :datetime
#  owner_code             :bigint
#  owner_document         :string
#  owner_document_digits  :string
#  owner_name             :string
#  owner_whatsapp_at      :datetime
#  ownership              :string
#  plate                  :string
#  raw_data               :jsonb            not null
#  registered_month_on    :date
#  removed_from_atua_at   :datetime
#  renavam                :string
#  risk_status            :string
#  source_updated_at      :datetime
#  state                  :string
#  state_code             :bigint
#  status                 :string
#  updated_month_on       :date
#  vehicle_kind           :string
#  vehicle_kind_code      :bigint
#  wheelset               :string
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  atua_import_id         :bigint
#  tenant_id              :bigint           not null
#
# Indexes
#
#  index_atua_vehicles_on_atua_import_id            (atua_import_id)
#  index_atua_vehicles_on_tenant_id_and_code        (tenant_id,code) UNIQUE
#  index_atua_vehicles_on_tenant_id_and_owner_code  (tenant_id,owner_code)
#  index_atua_vehicles_on_tenant_id_and_plate       (tenant_id,plate)
#  index_atua_vehicles_on_tenant_id_and_status      (tenant_id,status)
#
# Foreign Keys
#
#  fk_rails_...  (atua_import_id => atua_imports.id) ON DELETE => nullify
#  fk_rails_...  (tenant_id => tenants.id)
#
