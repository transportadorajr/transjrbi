module Copilot
  class BuildEvaluationScenarioCommand
    BRANCH_NAME = 'FILIAL EXEMPLO'.freeze
    SERIES = 1
    REPORT_TYPES = (FindOrdersCommand::REPORT_TYPES | FindMaintenanceCommand::REPORT_TYPES).freeze
    MAIN_TENANT = :main

    class << self
      def call(scenario, account:)
        new(scenario, account:).call
      end
    end

    def initialize(scenario, account:)
      @scenario = scenario
      @account = account
    end

    def call
      scenario.to_h { |key, records| [key, create_records(create_tenant(key), records)] }.fetch(MAIN_TENANT)
    end

    private

    attr_reader :scenario, :account

    def create_tenant(key)
      name = "#{self.class.name} #{key}"

      Tenant.create!(name:, trade_name: name, legal_id: SecureRandom.uuid).tap do |tenant|
        tenant.create_open_ai_account!(api_key: account.api_key, default_model: account.default_model)
      end
    end

    def create_records(tenant, records)
      create_imports(tenant, records.fetch(:synced_hours_ago))
      records.fetch(:manifests).each.with_index(1) { |attributes, code| create_manifest(tenant, code, attributes) }
      records.fetch(:transport_documents).each.with_index(1) { |attributes, code| create_document(tenant, code, attributes) }
      records.fetch(:maintenance_orders).each { |attributes| create_maintenance_order(tenant, attributes) }
      records.fetch(:faqs).each { |attributes| tenant.copilot_faqs.create!(attributes) }

      contacts = records.fetch(:contacts).each.with_index(1).to_h { |(key, attributes), position| [key, create_contact(tenant, position, attributes)] }
      records.fetch(:cargo_shipments).each { |attributes| create_cargo_shipment(tenant, attributes) }

      contacts
    end

    def create_imports(tenant, hours)
      REPORT_TYPES.each { |report_type| tenant.atua_imports.create!(report_type:, status_type: :succeeded, finished_at: hours.hours.ago) }
    end

    def create_manifest(tenant, code, attributes)
      date = attributes.fetch(:days_ago).days.ago.to_date

      tenant.atua_manifests.create!(
        **attributes.except(:days_ago), code:, series: SERIES, branch_name: BRANCH_NAME, issued_on: date, departure_on: date, imported_at: Time.current,
      )
    end

    def create_document(tenant, code, attributes)
      tenant.atua_transport_documents.create!(
        **attributes.except(:days_ago, :manifest), code:, series: SERIES, branch_name: BRANCH_NAME, document_kind: 'cte',
                                                   issued_at: attributes.fetch(:days_ago).days.ago, imported_at: Time.current
      )
      link_to_manifest(tenant, attributes) if attributes.key?(:manifest)
    end

    def link_to_manifest(tenant, attributes)
      tenant.atua_manifest_documents.create!(
        manifest_code: tenant.atua_manifests.find_by!(number: attributes.fetch(:manifest)).code, transport_document_number: attributes.fetch(:number),
        transport_document_series: SERIES, branch_name: BRANCH_NAME, imported_at: Time.current
      )
    end

    def create_maintenance_order(tenant, attributes)
      opened_at = attributes.fetch(:days_ago).days.ago
      finished_at = opened_at + 4.hours if attributes.fetch(:status_type) == 'finished'

      tenant.maintenance_orders.create!(**attributes.except(:days_ago), equipment_type: :truck_tractor, opened_at:, finished_at:)
    end

    def create_contact(tenant, position, attributes)
      driver = attributes[:driver_code] && create_driver(tenant, attributes)

      tenant.copilot_contacts.create!(**attributes.except(:driver_code), driver:, phone: "+55119#{80_000_000 + position}")
    end

    def create_driver(tenant, attributes)
      name = attributes.fetch(:name)

      tenant.drivers.create!(code: attributes.fetch(:driver_code), display_name: name).tap do |driver|
        tenant.employees.create!(name:, driver:, company_type: :transjr, gender_type: :male)
      end
    end

    def create_cargo_shipment(tenant, attributes)
      tenant.cargo_shipments.create!(
        **attributes.except(:driver_code, :loading_in_days, :delivery_in_days, :origin_city, :origin_state),
        employee: tenant.drivers.find_by!(code: attributes.fetch(:driver_code)).employee,
        origin_city: tenant.cities.find_or_create_by!(name: attributes.fetch(:origin_city), state: attributes.fetch(:origin_state)),
        loading_on: attributes.fetch(:loading_in_days).days.from_now.to_date,
        delivery_on: attributes.fetch(:delivery_in_days).days.from_now.to_date,
      )
    end
  end
end
