class JobPosition < ApplicationRecord
  include Activatable
  include Sortable

  AREA_TYPES = %i[driver mechanic administrative third_party_driver].freeze
  STAFF_AREA_TYPES = (AREA_TYPES - %i[third_party_driver]).freeze
  AREA_TYPES_BY_NAME = {
    'MOTORISTA DE CARRETA' => :driver,
    'MOTORISTA DE RODOTREM' => :driver,
    'MANOBRISTA' => :driver,
    'MECÂNICO' => :mechanic,
    'AUXILIAR DE MECÂNICO' => :mechanic,
    'ENCARREGADO DE OFICINA' => :mechanic,
  }.freeze
  FIXED_SUNDAY_OFF_AREAS = %i[mechanic administrative].freeze
  FIXED_DAYS_OFF = %i[monday tuesday wednesday thursday friday saturday].freeze

  sortable :name

  belongs_to :tenant

  has_many :employees, dependent: :restrict_with_exception

  enum :area_type, AREA_TYPES.index_with(&:to_s), validate: true
  enum :fixed_day_off_type, FIXED_DAYS_OFF.index_with(&:to_s), prefix: :fixed_day_off, validate: { allow_nil: true }

  validates :name, presence: true, uniqueness: { scope: :tenant_id }

  scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }
  scope :by_area_type, ->(area_type) { where(area_type: Array(area_type).map(&:to_s) & area_types.keys) }

  class << self
    def statuses
      {
        I18n.t('job_positions.status.active') => :active,
        I18n.t('job_positions.status.inactive') => :deactivated,
      }
    end

    def staff_area_type_options
      enum_options_for_select(:area_type).select { |_label, area_type| STAFF_AREA_TYPES.include?(area_type.to_sym) }
    end

    def area_type_for(name)
      AREA_TYPES_BY_NAME.fetch(name, :administrative)
    end
  end
end

# == Schema Information
#
# Table name: job_positions
#
#  id                 :bigint           not null, primary key
#  activated_at       :datetime
#  area_type          :enum             default("administrative"), not null
#  fixed_day_off_type :enum
#  name               :string           not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  tenant_id          :bigint           not null
#
# Indexes
#
#  index_job_positions_on_tenant_id                (tenant_id)
#  index_job_positions_on_tenant_id_and_area_type  (tenant_id,area_type)
#  index_job_positions_on_tenant_id_and_name       (tenant_id,name) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
