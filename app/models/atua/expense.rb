module Atua
  class Expense < ApplicationRecord
    include Sortable
    include Exportable

    include Importable

    ALLOCATION_TYPES = {
      'freight' => 'Atua::TransportDocument',
      'vehicle' => 'Atua::Vehicle',
      'overhead' => nil,
    }.freeze
    UNLOADING_HISTORY_CODES = [72, 474, 476].freeze
    FUEL_HISTORY_CODES = [11, 396, 482].freeze
    ADVANCE_ICMS_HISTORY_CODES = [503].freeze
    COMPONENT_CHANGE_HISTORY_CODES = { 512 => :oil, 330 => :battery }.freeze
    UNLOADING_DOCUMENT_NUMBER = /\A\s*(?:(\d{3,7})(?:\.0)?\s*|(\d{4,7})(?:\.0)?\D.*)\z/im

    export_field(:allocation, &:allocation_name)
    export_field(:origin) { |expense| expense.cost_object.try(:number) || expense.cost_object.try(:plate) }

    sortable :payee_name

    belongs_to :cost_object, polymorphic: true, optional: true
    belongs_to :vehicle, class_name: 'Atua::Vehicle', foreign_key: %i[tenant_id plate], primary_key: %i[tenant_id plate],
                         optional: true, inverse_of: false
    belongs_to :payee, class_name: 'Atua::Customer', foreign_key: %i[tenant_id payee_code], primary_key: %i[tenant_id code],
                       optional: true, inverse_of: :expenses
    has_many :allocations, class_name: 'Atua::ExpenseAllocation', inverse_of: :expense, dependent: :delete_all
    has_one :vehicle_component_change, foreign_key: :atua_expense_id, inverse_of: :atua_expense, dependent: nil

    monetize :amount_cents, :discount_cents, :total_cents, :net_amount_cents, :pis_credit_cents, :cofins_credit_cents,
             :withholdings_cents, :paid_cents, :icms_cents, :icms_credit_cents, allow_nil: true

    validates :code, presence: true, uniqueness: { scope: :tenant_id }

    scope :by_period, ->(start_date, end_date) { where(posted_on: date_range(start_date, end_date)) }
    scope :freight, -> { where(cost_object_type: ALLOCATION_TYPES['freight']) }
    scope :by_allocation, ->(allocation) {
      ALLOCATION_TYPES.key?(allocation.to_s) ? where(cost_object_type: ALLOCATION_TYPES[allocation.to_s]) : all
    }
    scope :by_plate, ->(plate) {
      plate = normalize_plate(plate)
      where(plate:).or(allocated_to(TransportDocument.by_plate(plate)))
    }
    scope :by_vehicle, ->(vehicle) {
      where(cost_object: vehicle).or(allocated_to(TransportDocument.by_vehicle(vehicle)))
    }
    scope :by_manifest, ->(manifest) {
      allocated_to(manifest.transport_documents.merge(ManifestDocument.active))
    }
    scope :by_period_start, ->(date) { by_period(date, nil) }
    scope :by_period_end, ->(date) { by_period(nil, date) }
    scope :by_payee, ->(code) { where(payee_code: code) }
    scope :by_payee_name, ->(name) { where(arel_table[:payee_name].matches("%#{sanitize_sql_like(name.to_s.strip)}%")) }
    scope :by_history, ->(code) { where(history_code: code) }
    scope :by_trip, ->(number) { where(trip_number: number) }
    scope :by_branch, ->(code) { where(branch_code: code) }
    scope :by_headquarters, ->(name) { where(headquarters_name: name) }
    scope :unloading, -> { where(history_code: UNLOADING_HISTORY_CODES) }
    scope :fuel, -> { where(history_code: FUEL_HISTORY_CODES) }
    scope :advance_icms, -> { where(history_code: ADVANCE_ICMS_HISTORY_CODES) }
    scope :component_changes, -> { where(history_code: COMPONENT_CHANGE_HISTORY_CODES.keys) }
    scope :by_spent_period, ->(period) { where(spent_on.between(period)) }

    class << self
      def allocated_to(transport_documents)
        where(id: ExpenseAllocation.where(transport_document_id: transport_documents.select(TransportDocument.arel_table[:id])).select(:expense_id))
      end

      def allocations
        ALLOCATION_TYPES.keys.index_by { |allocation| I18n.t("enums.atua/expense.allocation.#{allocation}") }
      end

      def total_by_allocation
        group(:cost_object_type).sum(:total_cents).to_h { |type, cents| [ALLOCATION_TYPES.key(type), Money.from_cents(cents)] }
      end

      def spent_on
        Arel::Nodes::NamedFunction.new('COALESCE', [arel_table[:document_on], arel_table[:posted_on]])
      end

      def unloading_transport_document_number(history_code, document_number)
        return unless UNLOADING_HISTORY_CODES.include?(history_code)

        UNLOADING_DOCUMENT_NUMBER.match(document_number.to_s)&.captures&.compact&.first&.to_i
      end
    end

    def component_type
      COMPONENT_CHANGE_HISTORY_CODES[history_code]
    end

    def split?
      transport_document_codes.size > 1
    end

    def allocation
      ALLOCATION_TYPES.key(cost_object_type)
    end

    def allocation_name
      I18n.t("enums.atua/expense.allocation.#{allocation}")
    end
  end
end

# == Schema Information
#
# Table name: atua_expenses
#
#  id                        :bigint           not null, primary key
#  accounting_account        :string
#  accounting_classification :string
#  accounting_on             :date
#  amount_cents              :bigint
#  apportionment_count       :integer
#  attachment_at             :datetime
#  branch_code               :bigint
#  branch_name               :string
#  cash_account_name         :string
#  code                      :bigint           not null
#  cofins_credit_cents       :bigint
#  cost_object_type          :string
#  description               :string
#  discount_cents            :bigint
#  document_key              :string
#  document_model            :string
#  document_number           :string
#  document_on               :date
#  document_series           :string
#  headquarters_name         :string
#  history_code              :bigint
#  history_name              :string
#  icms_cents                :bigint
#  icms_credit_cents         :bigint
#  icms_credit_percentage    :decimal(7, 4)
#  imported_at               :datetime         not null
#  installment_count         :integer
#  movement_code             :bigint
#  movement_on               :date
#  net_amount_cents          :bigint
#  observation               :text
#  odometer_km               :integer
#  paid_cents                :bigint
#  payee_code                :bigint
#  payee_document            :string
#  payee_document_digits     :string
#  payee_name                :string
#  pis_credit_cents          :bigint
#  plate                     :string
#  posted_at                 :datetime
#  posted_on                 :date
#  raw_data                  :jsonb            not null
#  removed_from_atua_at      :datetime
#  settled_on                :date
#  spending_kind             :string
#  total_cents               :bigint
#  transport_document_code   :bigint
#  transport_document_codes  :bigint           default([]), not null, is an Array
#  transport_document_number :string
#  transport_document_series :integer
#  trip_arrival_on           :date
#  trip_departure_on         :date
#  trip_driver_code          :bigint
#  trip_driver_name          :string
#  trip_expense_kind         :string
#  trip_number               :string
#  vehicle_model             :string
#  withholdings_cents        :bigint
#  created_at                :datetime         not null
#  updated_at                :datetime         not null
#  atua_import_id            :bigint
#  cost_object_id            :bigint
#  tenant_id                 :bigint           not null
#
# Indexes
#
#  index_atua_expenses_on_atua_import_id                         (atua_import_id)
#  index_atua_expenses_on_cost_object                            (cost_object_type,cost_object_id)
#  index_atua_expenses_on_tenant_id_and_code                     (tenant_id,code) UNIQUE
#  index_atua_expenses_on_tenant_id_and_headquarters_name        (tenant_id,headquarters_name)
#  index_atua_expenses_on_tenant_id_and_history_code             (tenant_id,history_code)
#  index_atua_expenses_on_tenant_id_and_payee_code               (tenant_id,payee_code)
#  index_atua_expenses_on_tenant_id_and_plate                    (tenant_id,plate)
#  index_atua_expenses_on_tenant_id_and_posted_on                (tenant_id,posted_on)
#  index_atua_expenses_on_tenant_id_and_transport_document_code  (tenant_id,transport_document_code)
#  index_atua_expenses_on_tenant_id_and_trip_number              (tenant_id,trip_number)
#
# Foreign Keys
#
#  fk_rails_...  (atua_import_id => atua_imports.id) ON DELETE => nullify
#  fk_rails_...  (tenant_id => tenants.id)
#
