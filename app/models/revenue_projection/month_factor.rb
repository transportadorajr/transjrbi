module RevenueProjection
  class MonthFactor < ApplicationRecord
    DEFAULT = 1.0
    LIMITS = 0.7..1.3
    MIN_OBSERVATIONS = 15

    belongs_to :tenant

    validates :month, :value, :learned_at, presence: true
    validates :month, uniqueness: { scope: :tenant_id }

    def learned?
      observations_count >= MIN_OBSERVATIONS
    end
  end
end

# == Schema Information
#
# Table name: revenue_projection_month_factors
#
#  id                 :bigint           not null, primary key
#  learned_at         :datetime         not null
#  month              :date             not null
#  observations_count :integer          default(0), not null
#  value              :decimal(6, 4)    not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  tenant_id          :bigint           not null
#
# Indexes
#
#  index_revenue_projection_month_factors_on_tenant_id_and_month  (tenant_id,month) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
