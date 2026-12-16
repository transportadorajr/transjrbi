module Atua
  class Customer < ApplicationRecord
    include Sortable
    include Exportable

    include Importable

    COUNTRIES = %i[argentina paraguay uruguay chile bolivia united_states italy other].freeze
    FOREIGN_STATE = 'EX'.freeze
    UNGROUPED = 'none'.freeze

    export_field(:customer_group) { |customer| customer.customer_group&.name }

    sortable :name

    belongs_to :customer_group, optional: true

    with_options class_name: 'Atua::TransportDocument', primary_key: %i[tenant_id code], inverse_of: false do
      has_many :sent_transport_documents, foreign_key: %i[tenant_id sender_code]
      has_many :received_transport_documents, foreign_key: %i[tenant_id recipient_code]
      has_many :paid_transport_documents, foreign_key: %i[tenant_id payer_code]
      has_many :taken_transport_documents, foreign_key: %i[tenant_id taker_code]
      has_many :consigned_transport_documents, foreign_key: %i[tenant_id consignee_code]
    end
    has_many :expenses, class_name: 'Atua::Expense', foreign_key: %i[tenant_id payee_code], primary_key: %i[tenant_id code],
                        inverse_of: :payee

    enum :country_type, COUNTRIES.index_with(&:to_s), prefix: :country, validate: { allow_nil: true }

    validates :code, presence: true, uniqueness: { scope: :tenant_id }

    scope :by_name, ->(name) {
      pattern = "%#{sanitize_sql_like(name)}%"
      where(arel_table[:name].matches(pattern)).or(where(arel_table[:trade_name].matches(pattern)))
    }
    scope :by_document, ->(document) { where(document_digits: document.to_s.gsub(/\D/, '')) }
    scope :with_cnpj, -> { where(arel_table[:document_digits].matches_regexp('^[0-9]{14}$')) }
    scope :by_city, ->(city) { where(arel_table[:city].matches("%#{sanitize_sql_like(city.to_s.strip)}%")) }
    scope :by_customer_group, ->(customer_group_id) {
      customer_group_id.to_s == UNGROUPED ? ungrouped : where(customer_group_id:)
    }
    scope :without_customer_group, -> { where(customer_group_id: nil) }
    scope :freight_takers, -> {
      documents = TransportDocument.arel_table
      where(TransportDocument.active.freights.where(documents[:tenant_id].eq(arel_table[:tenant_id]))
        .where(documents[:taker_code].eq(arel_table[:code])).arel.exists)
    }
    scope :ungrouped, -> { without_customer_group.freight_takers }
    scope :customer_group_edited, -> { where.not(customer_group_edited_at: nil) }
    scope :foreign, -> { where(state: FOREIGN_STATE) }
    scope :country_not_edited, -> { where(country_edited_at: nil) }

    def foreign?
      state.to_s.strip.upcase == FOREIGN_STATE
    end
  end
end

# == Schema Information
#
# Table name: atua_customers
#
#  id                       :bigint           not null, primary key
#  activity                 :string
#  city                     :string
#  city_code                :bigint
#  code                     :bigint           not null
#  complement               :string
#  country_edited_at        :datetime
#  country_type             :enum
#  customer_group_edited_at :datetime
#  district                 :string
#  document                 :string
#  document_digits          :string
#  emails                   :string           default([]), not null, is an Array
#  exporter_at              :datetime
#  imported_at              :datetime         not null
#  last_billed_on           :date
#  name                     :string
#  payment_method           :string
#  payment_term             :string
#  person_kind              :string
#  phone                    :string
#  raw_data                 :jsonb            not null
#  registered_on            :date
#  removed_from_atua_at     :datetime
#  simples_optant_at        :datetime
#  state                    :string
#  state_code               :bigint
#  state_registration       :string
#  status                   :string
#  street                   :string
#  trade_name               :string
#  updated_month_on         :date
#  whatsapp_at              :datetime
#  zip_code                 :string
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  atua_import_id           :bigint
#  customer_group_id        :bigint
#  tenant_id                :bigint           not null
#
# Indexes
#
#  index_atua_customers_on_atua_import_id                 (atua_import_id)
#  index_atua_customers_on_customer_group_id              (customer_group_id)
#  index_atua_customers_on_tenant_id_and_code             (tenant_id,code) UNIQUE
#  index_atua_customers_on_tenant_id_and_document_digits  (tenant_id,document_digits)
#  index_atua_customers_on_tenant_id_and_status           (tenant_id,status)
#
# Foreign Keys
#
#  fk_rails_...  (atua_import_id => atua_imports.id) ON DELETE => nullify
#  fk_rails_...  (customer_group_id => customer_groups.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
