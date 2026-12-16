module Tomtom
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :api_key

    validates :tenant_id, uniqueness: true

    def configured?
      api_key.present?
    end
  end
end

# == Schema Information
#
# Table name: tomtom_accounts
#
#  id         :bigint           not null, primary key
#  api_key    :text
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  tenant_id  :bigint           not null
#
# Indexes
#
#  index_tomtom_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
