module Atua
  class TransportDocument < ApplicationRecord
    include Importable
    include Sortable
    include Exportable
    include AdvanceIcms
    include EmptyLegDisregardable

    INACTIVITY_PERIOD = 12.months
    VALUE_COMPLEMENT = 'Complemento de Valores'.freeze
    TOLL_TOLERANCE_CENTS = 1
    FREIGHT_PARTS = %i[weight_freight_cents ad_valorem_cents other_charges_cents toll_cents icms_cents].freeze
    INTERNAL_TAKER_DOCUMENTS = %w[10212838000100 10212838000283 10212838000364 51628145000172 27676883000100 39622838000152].freeze
    CARGO_DESTINATIONS = %i[national export import].freeze
    ISSUED_PERIOD = 'issued'.freeze
    PERIOD_TYPES = ['posted', ISSUED_PERIOD].freeze
    CORRECTION_PATTERN = /(?:VE[IÍ]CULO|MOTORISTA|CARRETA \d+) ALTERAD[OA] PARA.*/i
    CORRECTION_IDENTIFIERS = /\s*(?:\(CPF[^)]*\)|-\s*RENAVAM\s*\S*)/i
    MANIFEST_ASSOCIATIONS = [{ transport_document_manifests: :manifest, manifest_documents: :manifest }].freeze

    with_options class_name: 'Atua::Customer', primary_key: %i[tenant_id code], optional: true, inverse_of: false do
      belongs_to :sender, foreign_key: %i[tenant_id sender_code]
      belongs_to :recipient, foreign_key: %i[tenant_id recipient_code]
      belongs_to :payer, foreign_key: %i[tenant_id payer_code]
      belongs_to :taker, foreign_key: %i[tenant_id taker_code]
      belongs_to :consignee, foreign_key: %i[tenant_id consignee_code]
    end
    with_options class_name: 'Atua::Vehicle', optional: true do
      belongs_to :vehicle, foreign_key: %i[tenant_id vehicle_code], primary_key: %i[tenant_id code], inverse_of: :transport_documents
      belongs_to :trailer, foreign_key: %i[tenant_id trailer_plate], primary_key: %i[tenant_id plate],
                           inverse_of: :trailer_transport_documents
    end

    belongs_to :driver, class_name: '::Driver', foreign_key: %i[tenant_id driver_code], primary_key: %i[tenant_id code],
                        optional: true, inverse_of: false
    belongs_to :origin_macro_region, class_name: 'MacroRegion', optional: true, inverse_of: :transport_documents
    belongs_to :product_group, optional: true, inverse_of: :transport_documents
    belongs_to :route_distance, optional: true, inverse_of: :transport_documents
    belongs_to :fiscal_cancellation_recorded_by, class_name: '::User', optional: true, inverse_of: false
    belongs_to :complemented_transport_document, class_name: 'Atua::TransportDocument', optional: true, inverse_of: :value_complements

    has_many :value_complements, class_name: 'Atua::TransportDocument', foreign_key: :complemented_transport_document_id,
                                 inverse_of: :complemented_transport_document

    has_many :transport_document_manifests, class_name: 'Atua::TransportDocumentManifest',
                                            foreign_key: %i[tenant_id transport_document_code], primary_key: %i[tenant_id code],
                                            inverse_of: :transport_document
    has_many :manifests, through: :transport_document_manifests
    has_many :manifest_documents, class_name: 'Atua::ManifestDocument',
                                  foreign_key: %i[tenant_id transport_document_number transport_document_series branch_name],
                                  primary_key: %i[tenant_id number series branch_name], inverse_of: :transport_document
    has_many :expense_allocations, class_name: 'Atua::ExpenseAllocation', inverse_of: :transport_document, dependent: :delete_all
    has_many :expenses, through: :expense_allocations
    has_many :empty_leg_transport_documents, foreign_key: %i[tenant_id transport_document_code], primary_key: %i[tenant_id code],
                                             inverse_of: :transport_document
    has_many :empty_legs, through: :empty_leg_transport_documents
    has_one :ce_empty_leg, class_name: 'EmptyLeg', foreign_key: %i[tenant_id next_transport_document_code], primary_key: %i[tenant_id code],
                           inverse_of: :next_transport_document
    has_many :freight_expenses, dependent: :delete_all, inverse_of: :transport_document
    has_one :freight_split, dependent: :delete, inverse_of: :transport_document
    has_many :toll_vouchers, class_name: 'Atua::TollVoucher', foreign_key: %i[tenant_id transport_document_number branch_code],
                             primary_key: %i[tenant_id number branch_code], inverse_of: :transport_document

    export_field(:trip_manifest) { |document| document[:trip_manifest_number] }
    export_field(:manifest_numbers) { |document| document.linked_manifest_numbers.without(document[:trip_manifest_number]).join(', ') }
    export_field(:origin_macro_region) { |document| document.origin_macro_region&.name }
    export_field(:product_group) { |document| document.product_group&.name }
    export_field(:complemented_transport_document) { |document| document.complemented_transport_document&.number }
    export_field(:customer_group, &:customer_group_name)
    export_field(:net, :money) { |document| document[:net_cents] }

    monetize :goods_value_cents, :freight_cents, :weight_freight_cents, :value_freight_cents, :ad_valorem_cents,
             :other_charges_cents, :toll_cents, :icms_base_cents, :icms_cents, :icms_st_cents, :federal_tax_cents,
             :ibs_cents, :cbs_cents, :result_cents, :driver_freight_cents, :advance_cents, :commission_cents,
             :insurance_cents, :cost_cents, allow_nil: true

    enum :cargo_destination_type, CARGO_DESTINATIONS.index_with(&:to_s), prefix: :cargo, validate: { allow_nil: true }

    time_based_flag :disagreed, scheduled: false
    time_based_flag :fiscally_canceled, scheduled: false

    sortable :customer_name, -> { sort_text(customer_group_name) }
    sortable :driver_name
    sortable :taker_name
    sortable :gross, -> { arel_table[:freight_cents] }
    sortable :net, -> { Arel.sql('net_cents') }
    sortable :issued_at, -> { arel_table[:issued_at] }
    sortable :fleet, -> { export_fleet_amount }
    sortable :international, -> { export_international_amount }

    validates :code, presence: true, uniqueness: { scope: :tenant_id }
    validates :number, presence: true

    scope :by_period, ->(start_date, end_date) { where(issued_at: time_range(start_date, end_date)) }
    scope :by_posted_period, ->(start_date, end_date) { where(posted_on: date_range(start_date, end_date)) }
    scope :by_period_start, ->(date) { by_posted_period(date, nil) }
    scope :by_period_end, ->(date) { by_posted_period(nil, date) }
    scope :by_number, ->(number) { where(number: number.to_s.strip) }
    scope :by_document_kind, ->(kind) { where(document_kind: kind) }
    scope :by_plate, ->(plate) {
      plate = normalize_plate(plate)
      where(plate:).or(where(trailer_plate: plate))
    }
    scope :by_vehicle, ->(vehicle) {
      where(tenant_id: vehicle.tenant_id).and(where(vehicle_code: vehicle.code).or(where(trailer_plate: vehicle.plate)))
    }
    scope :by_customer, ->(code) {
      where(sender_code: code).or(where(recipient_code: code)).or(where(payer_code: code))
        .or(where(taker_code: code)).or(where(consignee_code: code))
    }
    scope :by_payer, ->(code) { where(payer_code: code) }
    scope :by_taker, ->(code) { where(taker_code: code) }
    scope :with_internal_taker, -> {
      customers = Customer.arel_table

      where(taker_code: Customer.where(document_digits: INTERNAL_TAKER_DOCUMENTS).where(customers[:tenant_id].eq(arel_table[:tenant_id])).select(:code))
    }
    scope :by_driver, ->(code) { where(driver_code: code) }
    scope :drivers, -> {
      active.where.not(driver_code: nil).group(:driver_code).select(:driver_code, arel_table[:driver_name].maximum.as('driver_name')).order(arel_table[:driver_name].maximum)
    }
    scope :by_customer_group, ->(customer_group_id) {
      where(taker_code: Customer.where(customer_group_id:).select(:code))
    }
    scope :by_product_group, ->(product_group_id) { where(product_group_id: ProductGroup.where(parent_id: product_group_id).select(:id)) }
    scope :by_product, ->(product_id) { where(product_group_id: product_id) }
    scope :by_branch, ->(code) { where(branch_code: code) }
    scope :recently_issued, -> { where(issued_at: INACTIVITY_PERIOD.ago..) }
    scope :by_origin_macro_region, ->(macro_region_id) {
      where(origin_macro_region_id: macro_region_id.to_s == MacroRegion::OTHERS ? nil : macro_region_id)
    }
    scope :not_canceled, -> { where(canceled_at: nil) }
    scope :without_issuers, ->(codes) { where.not(issuer_code: codes).or(where(issuer_code: nil)) }
    scope :canceled, -> { where.not(canceled_at: nil) }
    scope :without_ce, -> { where(arel_table[:document_kind].is_distinct_from(MapTransportDocumentsCommand::DOCUMENT_KINDS['CE'])) }
    scope :without_value_complements, -> { where(arel_table[:issue_kind].is_distinct_from(VALUE_COMPLEMENT)) }
    scope :commissionable, -> {
      active.not_canceled.where(document_kind: MapTransportDocumentsCommand::DOCUMENT_KINDS['CTRC'])
        .where(arel_table[:issue_kind].is_distinct_from(VALUE_COMPLEMENT))
    }
    scope :icms_complements, -> {
      freight = Arel::Nodes::NamedFunction.new('COALESCE', [arel_table[:freight_cents], Arel::Nodes.build_quoted(0)])

      where(issue_kind: VALUE_COMPLEMENT).where(arel_table[:icms_cents].gt(0)).where(freight.lteq(arel_table[:icms_cents]))
    }
    scope :with_valid_manifest, -> {
      where(id: joins(:manifests).merge(TransportDocumentManifest.active).merge(Manifest.active.not_canceled).select(:id))
    }
    scope :export_loadings, -> {
      freights.where(document_kind: MapTransportDocumentsCommand::DOCUMENT_KINDS['CTRC'], cargo_destination_type: 'export')
        .where(arel_table[:issue_kind].is_distinct_from(VALUE_COMPLEMENT))
    }
    scope :vehicle_sales, -> { where(vehicle_sale: true) }
    scope :freights, -> { where(vehicle_sale: false) }
    scope :by_axles, ->(axles) { where(axles:) }
    scope :without_axles, ->(axles) { where(arel_table[:axles].not_in(axles).or(arel_table[:axles].eq(nil))) }
    scope :without_plates, ->(plates) { where(arel_table[:plate].not_in(plates).or(arel_table[:plate].eq(nil))) }
    scope :by_truck_group, ->(truck_group, grouped_periods) {
      outside_periods = TruckGroupPlate.issued_condition(arel_table, grouped_periods).not.or(arel_table[:plate].eq(nil))

      where(TruckGroupPlate.issued_condition(arel_table, truck_group.plate_periods).or(arel_table[:axles].in(truck_group.axles).and(outside_periods)))
    }
    scope :without_truck_group, ->(truck_group, grouped_periods) {
      where.not(id: TransportDocument.unscoped.by_truck_group(truck_group, grouped_periods).select(:id))
    }

    scope :with_freight_totals, -> { select(arel_table[Arel.star], net_freight.as('net_cents')) }
    scope :ce_trips, -> { active.not_canceled.freights.where(ce_trip_condition) }
    scope :empty_leg_ce_trips, -> { ce_trips.not_empty_leg_disregarded }
    scope :billing_only, -> { where(billing_only_condition) }
    scope :freight_split_candidates, ->(customer_group_ids) {
      active.not_canceled.freights.where(document_kind: MapTransportDocumentsCommand::DOCUMENT_KINDS['CTRC'])
        .where(arel_table[:issue_kind].is_distinct_from(VALUE_COMPLEMENT))
        .joins(:payer).where(atua_customers: { customer_group_id: customer_group_ids })
    }
    scope :arcelor_exports, -> { active.not_canceled.freights.billing_only }
    scope :arcelor_national_legs, -> { active.not_canceled.freights.where(arcelor_national_leg_condition) }
    scope :export_split_documents, -> {
      where(id: FreightSplit.select(:transport_document_id)).or(arcelor_exports).or(arcelor_national_legs)
    }
    scope :export_split_month_candidates, ->(customer_group_ids) {
      where(id: freight_split_candidates(customer_group_ids).select(:id)).or(arcelor_exports)
    }
    scope :by_issued_start, ->(date) { by_period(date, nil) }
    scope :by_issued_end, ->(date) { by_period(nil, date) }

    scope :with_trip_manifest, ->(tenant_id) { select(arel_table[Arel.star], Arel.sql("(#{trip_manifest_number_sql(tenant_id)})").as('trip_manifest_number')) }

    class << self
      def trip_manifest_number_sql(tenant_id)
        <<~SQL.squish
          SELECT atua_manifests.number
          FROM atua_manifest_documents
          INNER JOIN atua_manifests ON atua_manifests.tenant_id = atua_manifest_documents.tenant_id
            AND atua_manifests.code = atua_manifest_documents.manifest_code
          WHERE atua_manifest_documents.tenant_id = atua_transport_documents.tenant_id
            AND atua_manifest_documents.transport_document_number = atua_transport_documents.number
            AND atua_manifest_documents.transport_document_series = atua_transport_documents.series
            AND atua_manifest_documents.branch_name = atua_transport_documents.branch_name
            AND atua_manifest_documents.removed_from_atua_at IS NULL
            AND atua_manifests.id IN (#{Manifest.where(tenant_id:).trips.select(:id).to_sql})
          ORDER BY atua_manifests.plate IS DISTINCT FROM atua_transport_documents.plate, #{Manifest.trip_at.to_sql}, atua_manifests.code
          LIMIT 1
        SQL
      end

      def document_kinds
        MapTransportDocumentsCommand::DOCUMENT_KINDS.values.index_by { |kind| I18n.t(kind, scope: 'transport_documents.document_kinds') }
      end

      def period_types
        PERIOD_TYPES.index_by { |type| I18n.t(type, scope: 'transport_documents.period_types') }
      end

      def vehicle_sale?(record)
        record[:document_kind] == MapTransportDocumentsCommand::DOCUMENT_KINDS['CE'] &&
          INTERNAL_TAKER_DOCUMENTS.include?(record[:sender_document_digits]) &&
          record[:freight_cents].to_i.positive? && record[:freight_cents] == record[:goods_value_cents]
      end

      def vehicle_sale_condition
        arel_table[:document_kind].eq(MapTransportDocumentsCommand::DOCUMENT_KINDS['CE'])
          .and(arel_table[:sender_document_digits].in(INTERNAL_TAKER_DOCUMENTS))
          .and(arel_table[:freight_cents].gt(0))
          .and(arel_table[:freight_cents].eq(arel_table[:goods_value_cents]))
      end

      def international_vehicle(tenant)
        attributes = { plate: MapTransportDocumentsCommand::INTERNATIONAL_PLATE, trailer_plate: nil }
        vehicle_code = tenant.atua_vehicles.by_plate(MapTransportDocumentsCommand::INTERNATIONAL_PLATE).pick(:code)

        vehicle_code ? attributes.merge(vehicle_code:) : attributes
      end

      def billing_only_condition
        arel_table[:document_kind].eq(MapTransportDocumentsCommand::DOCUMENT_KINDS['CE'])
          .and(arel_table[:plate].eq(MapTransportDocumentsCommand::INTERNATIONAL_PLATE).or(billed_to_border))
      end

      def ce_trip_condition
        arel_table[:document_kind].eq(MapTransportDocumentsCommand::DOCUMENT_KINDS['CE'])
          .and(arel_table[:plate].not_eq(nil)).and(arel_table[:plate].not_eq(''))
          .and(arel_table[:plate].not_eq(MapTransportDocumentsCommand::INTERNATIONAL_PLATE))
          .and(Arel::Nodes::NamedFunction.new('COALESCE', [Arel::Nodes::Grouping.new(billed_to_border), Arel::Nodes::False.new]).not)
          .and(without_manifest)
      end

      def without_manifest
        documents = ManifestDocument.arel_table

        ManifestDocument.active.where(documents[:tenant_id].eq(arel_table[:tenant_id]))
          .where(documents[:transport_document_number].eq(arel_table[:number]))
          .where(documents[:transport_document_series].eq(arel_table[:series]))
          .where(documents[:branch_name].eq(arel_table[:branch_name])).arel.exists.not
      end

      def issued_on_sql
        "(atua_transport_documents.issued_at AT TIME ZONE 'UTC' AT TIME ZONE #{connection.quote(Time.zone.tzinfo.name)})::date"
      end

      def last_ce_trip_before(tenant_id, plate, time, code: nil)
        issued_at = arel_table[:issued_at]
        before = issued_at.lt(time)
        before = before.or(issued_at.eq(time).and(arel_table[:code].lt(code))) if code

        empty_leg_ce_trips.where(tenant_id:, plate:).where(before).order(issued_at: :desc, code: :desc).first
      end

      def arcelor_export_condition
        Arel::Nodes::NamedFunction.new('COALESCE', [Arel::Nodes::Grouping.new(billing_only_condition), Arel::Nodes::False.new])
      end

      def arcelor_national_leg_condition
        arel_table[:document_kind].eq(MapTransportDocumentsCommand::DOCUMENT_KINDS['CTRC'])
          .and(arel_table[:cargo_destination_type].eq(cargo_destination_types[:export]))
          .and(arel_table[:taker_name].matches("%#{MapTransportDocumentsCommand::BILLING_ORIGIN_TAKER}%"))
      end

      def export_fleet_amount
        national_leg_freight = Arel::Nodes::Case.new.when(arcelor_national_leg_condition).then(zero_if_null(:freight_cents)).else(0)

        Arel::Nodes::NamedFunction.new('COALESCE', [split_value(:fleet_amount_cents), national_leg_freight])
      end

      def export_international_amount
        freight = Arel::Nodes::Case.new.when(arcelor_national_leg_condition).then(0).else(zero_if_null(:freight_cents))

        Arel::Nodes::NamedFunction.new('COALESCE', [split_value(:international_amount_cents), freight])
      end

      def export_weight_tons
        weight = Arel::Nodes::Case.new.when(arcelor_national_leg_condition).then(0).else(document_weight_tons)

        Arel::Nodes::NamedFunction.new('COALESCE', [split_value(:weight_tons), weight, Arel::Nodes.build_quoted(0)])
      end

      def billed_to_border
        arel_table[:destination_city].eq(MapTransportDocumentsCommand::BILLING_DESTINATION[:destination_city])
          .and(arel_table[:destination_state].eq(MapTransportDocumentsCommand::BILLING_DESTINATION[:destination_state]))
          .and(arel_table[:taker_name].matches("%#{MapTransportDocumentsCommand::BILLING_ORIGIN_TAKER}%"))
      end

      def fleet_freight
        Arel::Nodes::NamedFunction.new('COALESCE', [split_fleet_amount, arel_table[:freight_cents]])
      end

      def fleet_net_freight
        fleet_amount = split_fleet_amount
        freight = Arel::Nodes::NamedFunction.new('NULLIF', [arel_table[:freight_cents], Arel::Nodes.build_quoted(0)])
        share = Arel::Nodes::Division.new(Arel::Nodes::Multiplication.new(Arel::Nodes::Grouping.new(net_freight), fleet_amount), freight)

        Arel::Nodes::Case.new.when(Arel::Nodes::Equality.new(fleet_amount, nil)).then(net_freight)
          .else(Arel::Nodes::NamedFunction.new('ROUND', [share]))
      end

      def split_billing_by(relation, column)
        fleet = relation.group(column).sum(fleet_freight).transform_values(&:to_i)
        return fleet unless column == :plate

        international = relation.joins(:freight_split).group(FreightSplit.arel_table[:international_plate])
          .sum(FreightSplit.arel_table[:international_amount_cents])
        fleet.merge(international) { |_plate, fleet_cents, international_cents| fleet_cents + international_cents }
      end

      def net_freight
        Arel::Nodes::Case.new.when(arel_table[:canceled_at].eq(nil)).then(net_freight_of_document)
      end

      def net_freight_of_document
        zero_if_null(:freight_cents) - Arel::Nodes::Grouping.new(freight_expenses_total.arel) - expenses_with_complements - discounted_toll
      end

      def expenses_with_complements
        Arel::Nodes::Grouping.new(
          Arel::Nodes::Subtraction.new(
            Arel::Nodes::Addition.new(Arel::Nodes::Grouping.new(expenses_total.arel), complement_transfer),
            Arel::Nodes::Grouping.new(complement_credits_total),
          ),
        )
      end

      def complement_credits_total
        complements = arel_table.alias('value_complements')

        Arel::SelectManager.new(complements).project(sum_or_zero(complements[:freight_cents]))
          .where(complements[:complemented_transport_document_id].eq(arel_table[:id]))
          .where(complements[:removed_from_atua_at].eq(nil))
          .where(complements[:canceled_at].eq(nil))
      end

      def complement_transfer
        Arel::Nodes::Case.new.when(arel_table[:complemented_transport_document_id].not_eq(nil)).then(zero_if_null(:freight_cents)).else(0)
      end

      def freight_expenses_total
        FreightExpense.where(FreightExpense.arel_table[:transport_document_id].eq(arel_table[:id]))
          .select(sum_or_zero(FreightExpense.arel_table[:amount_cents]))
      end

      def expenses_total
        allocations = Atua::ExpenseAllocation.arel_table

        Atua::ExpenseAllocation.active.where(allocations[:transport_document_id].eq(arel_table[:id])).select(sum_or_zero(allocations[:amount_cents]))
      end

      def customer_group_name
        customers = Customer.arel_table
        group_name = Customer.joins(:customer_group).where(customers[:tenant_id].eq(arel_table[:tenant_id]))
          .where(customers[:code].eq(arel_table[:taker_code])).select(CustomerGroup.arel_table[:name]).limit(1)

        Arel::Nodes::NamedFunction.new('COALESCE', [Arel::Nodes::Grouping.new(group_name.arel), arel_table[:taker_name]])
      end

      def sum_or_zero(column)
        Arel::Nodes::NamedFunction.new('COALESCE', [column.sum, Arel::Nodes.build_quoted(0)])
      end

      def export_origin
        Arel::Nodes::Grouping.new(
          arel_table[:origin_city].eq(MapTransportDocumentsCommand::REAL_ORIGIN[:origin_city])
            .and(arel_table[:origin_state].eq(MapTransportDocumentsCommand::REAL_ORIGIN[:origin_state]))
            .and(arel_table[:document_kind].eq(MapTransportDocumentsCommand::DOCUMENT_KINDS['CE']))
            .and(arel_table[:plate].eq(MapTransportDocumentsCommand::INTERNATIONAL_PLATE)
              .or(arel_table[:taker_name].matches("%#{MapTransportDocumentsCommand::BILLING_ORIGIN_TAKER}%"))),
        )
      end

      def discounted_toll
        Arel::Nodes::Case.new
          .when(toll_outside_freight).then(0)
          .when(toll_reimbursed_by_taker).then(0)
          .else(carrier_toll)
      end

      def undiscounted_toll
        Arel::Nodes::Case.new
          .when(toll_outside_freight).then(arel_table[:toll_cents])
          .when(toll_reimbursed_by_taker).then(carrier_toll)
          .else(0)
      end

      def toll_vouchers_total
        vouchers = TollVoucher.arel_table

        TollVoucher.active.not_canceled
          .where(vouchers[:tenant_id].eq(arel_table[:tenant_id]))
          .where(vouchers[:transport_document_number].eq(arel_table[:number]))
          .where(vouchers[:branch_code].eq(arel_table[:branch_code]))
          .select(sum_or_zero(TollVoucher.discounted_toll))
      end

      def taker_names_by_code
        where.not(taker_name: [nil, '']).distinct.pluck(:taker_code, :taker_name)
          .group_by(&:first).transform_values { |rows| rows.map(&:last) }
      end

      private

      def split_fleet_amount
        split_value(:fleet_amount_cents)
      end

      def split_value(column)
        Arel::Nodes::Grouping.new(FreightSplit.where(FreightSplit.arel_table[:transport_document_id].eq(arel_table[:id])).select(column).arel)
      end

      def document_weight_tons
        tons = arel_table[:weight_tons]
        kg = arel_table[:weight_kg]
        scaled_tons = Arel::Nodes::Case.new.when(tons.gt(TonnageRate::WEIGHT_KG_ABOVE)).then(Arel::Nodes::Division.new(tons, 1000)).else(tons)

        Arel::Nodes::Case.new
          .when(tons.gt(0)).then(round_tons(scaled_tons))
          .when(kg.gt(0)).then(round_tons(Arel::Nodes::Division.new(kg, 1000)))
      end

      def round_tons(expression)
        Arel::Nodes::NamedFunction.new('ROUND', [expression, Arel::Nodes.build_quoted(3)])
      end

      def carrier_toll
        Arel::Nodes::Case.new
          .when(zero_if_null(:toll_cents).gt(0)).then(arel_table[:toll_cents])
          .else(Arel::Nodes::Grouping.new(toll_vouchers_total.arel))
      end

      def toll_reimbursed_by_taker
        customers = Customer.arel_table

        Customer.joins(:customer_group).where(customers[:tenant_id].eq(arel_table[:tenant_id]))
          .where(customers[:code].eq(arel_table[:taker_code])).where(customer_groups: { toll_reimbursed: true }).arel.exists
      end

      def toll_outside_freight
        columns = FREIGHT_PARTS.map { |column| zero_if_null(column) }
        parts = columns.drop(1).sum(columns.first)
        difference = Arel::Nodes::NamedFunction.new('ABS', [Arel::Nodes::Grouping.new(zero_if_null(:freight_cents) - parts)])

        zero_if_null(:toll_cents).gt(0).and(difference.gt(TOLL_TOLERANCE_CENTS))
      end

      def zero_if_null(column)
        Arel::Nodes::NamedFunction.new('COALESCE', [arel_table[column], Arel::Nodes.build_quoted(0)])
      end
    end

    def customer_group_name
      taker&.customer_group&.name.presence || taker_name
    end

    def driver_display_name
      driver&.display_name.presence || driver_name.presence
    end

    def canceled?
      canceled_at.present?
    end

    def fiscally_cancelable?
      active? && !canceled? && document_kind == MapTransportDocumentsCommand::DOCUMENT_KINDS['CTRC']
    end

    def validate_revert_fiscal_cancellation
      unless fiscally_canceled?
        errors.add(:base, :not_fiscally_canceled)
        return
      end

      TransportDocuments::RevertFiscalCancellationCommand.call(self)
    end

    def complement_credits
      value_complements.active.not_canceled
    end

    def complement_credit
      Money.from_cents(-freight_cents.to_i)
    end

    def complement_transfer
      Money.from_cents(complemented_transport_document_id && !canceled? ? freight_cents.to_i : 0)
    end

    def toll_placement
      return :none unless toll_cents.to_i.positive?

      toll_in_freight? ? :in_freight : :outside_freight
    end

    def toll_voucher_paid
      Money.from_cents(toll_vouchers.active.not_canceled.sum(:toll_cents))
    end

    def atua_toll_kind
      raw_data['id_pedagio_ctrc'].presence
    end

    def linked_manifests
      Manifest.where(tenant_id:).and(
        Manifest.where(id: manifests.select(:id)).or(Manifest.where(code: manifest_documents.active.select(:manifest_code))),
      )
    end

    def linked_manifest_numbers
      links = transport_document_manifests.to_a + manifest_documents.select(&:active?)
      linked = links.filter_map(&:manifest).select(&:active?).uniq.sort_by { |manifest| [manifest.issued_on || Date.new, manifest.number] }

      linked.any? ? linked.map(&:number) : manifest_numbers
    end

    def corrections
      raw_data['ds_observacao'].to_s.split(/[|#]/).filter_map { |note| note[CORRECTION_PATTERN]&.gsub(CORRECTION_IDENTIFIERS, '')&.strip }
    end

    def corrected?
      original_plate.present? || corrections.any?
    end

    def toll_voucher_issuer
      raw_data['nm_emissao_vale_pedagio'].presence
    end

    def previous_trip
      [Manifest.last_trip_before(tenant_id, plate, issued_at), self.class.last_ce_trip_before(tenant_id, plate, issued_at, code:)]
        .compact.max_by(&:trip_time)
    end

    def trip_time
      issued_at
    end

    def empty_leg_recalculation_on
      issued_at&.to_date
    end

    def leg_documents
      [self]
    end

    def atua_distance_km
      distance_adjusted_at ? original_distance_km : distance_km
    end

    private

    def toll_in_freight?
      (freight_cents.to_i - FREIGHT_PARTS.sum { |column| self[column].to_i }).abs <= TOLL_TOLERANCE_CENTS
    end
  end
end

# == Schema Information
#
# Table name: atua_transport_documents
#
#  id                                 :bigint           not null, primary key
#  access_key                         :string
#  ad_valorem_cents                   :bigint
#  advance_cents                      :bigint
#  agency_code                        :bigint
#  agency_name                        :string
#  arrival_on                         :date
#  axles                              :integer
#  billing_number                     :string
#  branch_code                        :bigint
#  branch_name                        :string
#  canceled_at                        :datetime
#  cancellation_reason                :string
#  cargo_destination_type             :enum
#  cbs_cents                          :bigint
#  cfop                               :integer
#  charged_at                         :datetime
#  ciot                               :string
#  code                               :bigint           not null
#  commission_cents                   :bigint
#  complemented_number                :string
#  consignee_code                     :bigint
#  consignee_document                 :string
#  consignee_document_digits          :string
#  consignee_name                     :string
#  cost_cents                         :bigint
#  cte_status                         :string
#  destination_city                   :string
#  destination_city_code              :bigint
#  destination_state                  :string
#  disagreed_at                       :datetime
#  distance_adjusted_at               :datetime
#  distance_edited_at                 :datetime
#  distance_km                        :decimal(14, 2)
#  document_kind                      :string
#  driver_code                        :bigint
#  driver_document                    :string
#  driver_document_digits             :string
#  driver_freight_cents               :bigint
#  driver_name                        :string
#  due_dates                          :date             default([]), not null, is an Array
#  empty_leg_disregarded_at           :datetime
#  federal_tax_cents                  :bigint
#  fiscal_cancellation_note           :string
#  fiscal_cancellation_recorded_at    :datetime
#  fiscally_canceled_at               :datetime
#  freight_cents                      :bigint
#  goods_invoice_keys                 :string           default([]), not null, is an Array
#  goods_invoice_numbers              :string           default([]), not null, is an Array
#  goods_value_cents                  :bigint
#  headquarters_code                  :bigint
#  headquarters_name                  :string
#  ibs_cents                          :bigint
#  icms_base_cents                    :bigint
#  icms_cents                         :bigint
#  icms_st_cents                      :bigint
#  imported_at                        :datetime         not null
#  insurance_cents                    :bigint
#  issue_kind                         :string
#  issued_at                          :datetime
#  issuer_code                        :integer
#  issuer_name                        :string
#  manifest_numbers                   :string           default([]), not null, is an Array
#  ncm                                :string
#  nfse_pending_at                    :datetime
#  number                             :string           not null
#  operational_unit                   :string
#  origin_city                        :string
#  origin_city_code                   :bigint
#  origin_state                       :string
#  original_distance_km               :decimal(14, 2)
#  original_plate                     :string
#  other_charges_cents                :bigint
#  payer_code                         :bigint
#  payer_document                     :string
#  payer_document_digits              :string
#  payer_name                         :string
#  plate                              :string
#  posted_on                          :date
#  product_name                       :string
#  product_quantity                   :decimal(14, 3)
#  raw_data                           :jsonb            not null
#  recipient_code                     :bigint
#  recipient_document                 :string
#  recipient_document_digits          :string
#  recipient_name                     :string
#  removed_from_atua_at               :datetime
#  result_cents                       :bigint
#  result_margin_percentage           :decimal(12, 4)
#  route                              :string
#  sender_code                        :bigint
#  sender_document                    :string
#  sender_document_digits             :string
#  sender_name                        :string
#  series                             :integer
#  service_kind                       :string
#  shipment_number                    :string
#  taker_code                         :bigint
#  taker_name                         :string
#  toll_cents                         :bigint
#  trailer_plate                      :string
#  value_freight_cents                :bigint
#  vehicle_code                       :bigint
#  vehicle_ownership                  :string
#  vehicle_sale                       :boolean          default(FALSE), not null
#  weight_freight_cents               :bigint
#  weight_kg                          :decimal(14, 2)
#  weight_tons                        :decimal(14, 3)
#  created_at                         :datetime         not null
#  updated_at                         :datetime         not null
#  atua_import_id                     :bigint
#  complemented_transport_document_id :bigint
#  empty_leg_disregarded_by_id        :bigint
#  fiscal_cancellation_recorded_by_id :bigint
#  origin_macro_region_id             :bigint
#  product_group_id                   :bigint
#  route_distance_id                  :bigint
#  tenant_id                          :bigint           not null
#
# Indexes
#
#  idx_on_complemented_transport_document_id_6691e9e8ef            (complemented_transport_document_id)
#  idx_on_fiscal_cancellation_recorded_by_id_f812a095a3            (fiscal_cancellation_recorded_by_id)
#  idx_on_tenant_id_number_series_branch_name_82ba4806a5           (tenant_id,number,series,branch_name)
#  index_atua_transport_documents_on_atua_import_id                (atua_import_id)
#  index_atua_transport_documents_on_empty_leg_disregarded_by_id   (empty_leg_disregarded_by_id)
#  index_atua_transport_documents_on_manifest_numbers              (manifest_numbers) USING gin
#  index_atua_transport_documents_on_origin_macro_region_id        (origin_macro_region_id)
#  index_atua_transport_documents_on_product_group_id              (product_group_id)
#  index_atua_transport_documents_on_route_distance_id             (route_distance_id)
#  index_atua_transport_documents_on_tenant_id_and_code            (tenant_id,code) UNIQUE
#  index_atua_transport_documents_on_tenant_id_and_consignee_code  (tenant_id,consignee_code)
#  index_atua_transport_documents_on_tenant_id_and_cte_status      (tenant_id,cte_status)
#  index_atua_transport_documents_on_tenant_id_and_issued_at       (tenant_id,issued_at)
#  index_atua_transport_documents_on_tenant_id_and_issuer_code     (tenant_id,issuer_code)
#  index_atua_transport_documents_on_tenant_id_and_payer_code      (tenant_id,payer_code)
#  index_atua_transport_documents_on_tenant_id_and_plate           (tenant_id,plate)
#  index_atua_transport_documents_on_tenant_id_and_posted_on       (tenant_id,posted_on)
#  index_atua_transport_documents_on_tenant_id_and_recipient_code  (tenant_id,recipient_code)
#  index_atua_transport_documents_on_tenant_id_and_sender_code     (tenant_id,sender_code)
#  index_atua_transport_documents_on_tenant_id_and_taker_code      (tenant_id,taker_code)
#  index_atua_transport_documents_on_tenant_id_and_trailer_plate   (tenant_id,trailer_plate)
#  index_atua_transport_documents_on_tenant_id_and_vehicle_code    (tenant_id,vehicle_code)
#  index_atua_transport_documents_on_tenant_id_and_vehicle_sale    (tenant_id,vehicle_sale)
#
# Foreign Keys
#
#  fk_rails_...  (atua_import_id => atua_imports.id) ON DELETE => nullify
#  fk_rails_...  (complemented_transport_document_id => atua_transport_documents.id) ON DELETE => nullify
#  fk_rails_...  (empty_leg_disregarded_by_id => users.id)
#  fk_rails_...  (fiscal_cancellation_recorded_by_id => users.id)
#  fk_rails_...  (origin_macro_region_id => macro_regions.id) ON DELETE => nullify
#  fk_rails_...  (product_group_id => product_groups.id)
#  fk_rails_...  (route_distance_id => route_distances.id) ON DELETE => nullify
#  fk_rails_...  (tenant_id => tenants.id)
#
