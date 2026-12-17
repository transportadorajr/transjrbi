class City < ApplicationRecord
  include Activatable
  include Sortable
  include Exportable

  export_field(:macro_region) { |city| city.macro_region&.name }

  sortable :name
  sortable :state

  belongs_to :tenant
  belongs_to :macro_region, optional: true

  has_many :work_schedule_days, dependent: :nullify
  has_many :cargo_shipments, foreign_key: :origin_city_id, inverse_of: :origin_city, dependent: :restrict_with_error

  time_based_flag :base, scheduled: false

  validates :name, presence: true, uniqueness: { scope: %i[tenant_id state] }
  validates :state, format: { with: /\A[A-Z]{2}\z/ }

  scope :by_name, ->(name) { where(unaccented(arel_table[:name]).matches(unaccented(Arel::Nodes.build_quoted("%#{sanitize_sql_like(name)}%")))) }
  scope :by_state, ->(state) { where(state: state.to_s.strip.upcase) }
  scope :by_macro_region, ->(macro_region_id) {
    where(macro_region_id: macro_region_id.to_s == MacroRegion::OTHERS ? nil : macro_region_id)
  }
  scope :by_base, ->(value) { value.to_s == 'base' ? base : not_base }

  class << self
    def unaccented(node)
      Arel::Nodes::NamedFunction.new('unaccent', [node])
    end
  end

  def compacted_name
    CustomerGroup.compact(name)
  end

  class << self
    def statuses
      {
        I18n.t('cities.index.active') => :active,
        I18n.t('cities.index.deactivated') => :deactivated,
      }
    end

    def base_options
      {
        I18n.t('cities.base.base') => :base,
        I18n.t('cities.base.not_base') => :not_base,
      }
    end
  end
end

# == Schema Information
#
# Table name: cities
#
#  id              :bigint           not null, primary key
#  activated_at    :datetime
#  base_at         :datetime
#  name            :string           not null
#  state           :string           not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  macro_region_id :bigint
#  tenant_id       :bigint           not null
#
# Indexes
#
#  index_cities_on_macro_region_id               (macro_region_id)
#  index_cities_on_tenant_id                     (tenant_id)
#  index_cities_on_tenant_id_and_state_and_name  (tenant_id,state,name) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (macro_region_id => macro_regions.id) ON DELETE => nullify
#  fk_rails_...  (tenant_id => tenants.id)
#
