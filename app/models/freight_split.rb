class FreightSplit < ApplicationRecord
  include Sortable

  belongs_to :tenant
  belongs_to :transport_document, class_name: 'Atua::TransportDocument', inverse_of: :freight_split
  belongs_to :freight_split_rule, inverse_of: :freight_splits

  monetize :rate_cents, :fleet_amount_cents, :international_amount_cents

  sortable :driver_name, -> { sort_text(Atua::TransportDocument.arel_table[:driver_name]) }
  sortable :gross, -> { Atua::TransportDocument.arel_table[:freight_cents] }
  sortable :fleet, -> { arel_table[:fleet_amount_cents] }
  sortable :international, -> { arel_table[:international_amount_cents] }

  validates :weight_tons, :calculated_at, :international_plate, :international_driver_name, presence: true

  scope :by_period_start, ->(date) { joins(:transport_document).where(issued_at.gteq(date.to_date.in_time_zone.beginning_of_day)) }
  scope :by_period_end, ->(date) { joins(:transport_document).where(issued_at.lteq(date.to_date.in_time_zone.end_of_day)) }

  class << self
    def issued_at
      Atua::TransportDocument.arel_table[:issued_at]
    end
  end
end

# == Schema Information
#
# Table name: freight_splits
#
#  id                         :bigint           not null, primary key
#  calculated_at              :datetime         not null
#  fleet_amount_cents         :bigint           not null
#  international_amount_cents :bigint           not null
#  international_driver_code  :bigint
#  international_driver_name  :string           not null
#  international_plate        :string           not null
#  rate_cents                 :bigint           not null
#  weight_tons                :decimal(14, 3)   not null
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#  freight_split_rule_id      :bigint           not null
#  tenant_id                  :bigint           not null
#  transport_document_id      :bigint           not null
#
# Indexes
#
#  index_freight_splits_on_freight_split_rule_id              (freight_split_rule_id)
#  index_freight_splits_on_tenant_id                          (tenant_id)
#  index_freight_splits_on_tenant_id_and_international_plate  (tenant_id,international_plate)
#  index_freight_splits_on_transport_document_id              (transport_document_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (freight_split_rule_id => freight_split_rules.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (transport_document_id => atua_transport_documents.id)
#
