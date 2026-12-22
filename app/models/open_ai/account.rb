module OpenAi
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :api_key

    validates :tenant_id, uniqueness: true
    validates :default_model, presence: true

    def configured?
      api_key.present?
    end
  end
end

# == Schema Information
#
# Table name: open_ai_accounts
#
#  id            :bigint           not null, primary key
#  api_key       :text
#  default_model :string           default("gpt-6-luna"), not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  tenant_id     :bigint           not null
#
# Indexes
#
#  index_open_ai_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
