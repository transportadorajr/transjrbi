module R2
  class Account < ApplicationRecord
    belongs_to :tenant

    validates :tenant_id, uniqueness: true

    def configured?
      account_id.present? && bucket.present? && R2.credentials_configured?
    end
  end
end

# == Schema Information
#
# Table name: r2_accounts
#
#  id         :bigint           not null, primary key
#  bucket     :string
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  account_id :string
#  tenant_id  :bigint           not null
#
# Indexes
#
#  index_r2_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
