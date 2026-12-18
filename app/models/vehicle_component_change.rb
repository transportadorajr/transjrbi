class VehicleComponentChange < ApplicationRecord
  include Sortable
  include Exportable

  COMPONENTS = %i[oil battery arla_filter].freeze
  MERCEDES_COMPONENTS = %i[arla_filter].freeze
  DEFAULT_INTERVALS_KM = { oil: 40_000 }.freeze
  SOURCES = %w[atua manual].freeze

  belongs_to :tenant
  belongs_to :created_by, class_name: 'User', optional: true
  belongs_to :atua_expense, class_name: 'Atua::Expense', optional: true

  time_based_flag :odometer_review, scheduled: false

  enum :component_type, COMPONENTS.index_with(&:to_s), validate: true

  export_field(:created_by) { |change| change.created_by&.name }
  export_field(:next_change_km, :integer, &:next_change_km)
  export_field(:cost, :money) { |change| change.atua_expense&.total_cents }

  sortable :plate
  sortable :changed_on, -> { arel_table[:changed_on] }
  sortable :odometer_km, -> { arel_table[:odometer_km] }

  validates :plate, :changed_on, :odometer_km, :interval_km, presence: true

  scope :by_plate, ->(plate) { where(arel_table[:plate].matches("%#{sanitize_sql_like(Atua::Vehicle.normalize_plate(plate))}%")) }
  scope :by_component_type, ->(component_type) { COMPONENTS.include?(component_type.to_s.to_sym) ? where(component_type:) : all }
  scope :by_source, ->(source) {
    case source.to_s
    when 'atua' then where.not(atua_expense_id: nil)
    when 'manual' then where(atua_expense_id: nil)
    else all
    end
  }
  scope :latest, -> { where(id: select('DISTINCT ON (plate, component_type) id').order(:plate, :component_type, changed_on: :desc, id: :desc)) }

  class << self
    def components_for(vehicle)
      vehicle&.mercedes? ? COMPONENTS : COMPONENTS - MERCEDES_COMPONENTS
    end

    def default_interval_km(component_type)
      DEFAULT_INTERVALS_KM[component_type.to_s.to_sym]
    end

    def sources
      SOURCES.index_by { |source| I18n.t(source, scope: 'vehicle_component_changes.sources') }
    end
  end

  def next_change_km
    odometer_km + interval_km
  end

  def cost
    atua_expense&.total
  end

  def km_alert?
    interval_km.positive?
  end
end

# == Schema Information
#
# Table name: vehicle_component_changes
#
#  id                 :bigint           not null, primary key
#  changed_on         :date             not null
#  component_type     :enum             not null
#  interval_km        :integer          not null
#  notes              :text
#  odometer_km        :integer          not null
#  odometer_review_at :datetime
#  plate              :string           not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  atua_expense_id    :bigint
#  created_by_id      :bigint
#  tenant_id          :bigint           not null
#
# Indexes
#
#  idx_on_tenant_id_plate_component_type_changed_on_5d56fe75f1  (tenant_id,plate,component_type,changed_on)
#  index_vehicle_component_changes_on_atua_expense_id           (atua_expense_id) UNIQUE
#  index_vehicle_component_changes_on_created_by_id             (created_by_id)
#  index_vehicle_component_changes_on_tenant_id                 (tenant_id)
#
# Foreign Keys
#
#  fk_rails_...  (atua_expense_id => atua_expenses.id) ON DELETE => cascade
#  fk_rails_...  (created_by_id => users.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
