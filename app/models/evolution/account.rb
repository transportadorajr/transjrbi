module Evolution
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :api_key
    encrypts :instance_token
    encrypts :webhook_token

    validates :tenant_id, uniqueness: true
    validates :url, format: { with: URI::RFC2396_PARSER.make_regexp(%w[http https]) }, allow_blank: true

    def configured?
      url.present? && api_key.present? && instance_name.present?
    end
  end
end

# == Schema Information
#
# Table name: evolution_accounts
#
#  id             :bigint           not null, primary key
#  api_key        :text
#  instance_name  :string
#  instance_token :text
#  url            :string
#  webhook_token  :text
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  tenant_id      :bigint           not null
#
# Indexes
#
#  index_evolution_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
