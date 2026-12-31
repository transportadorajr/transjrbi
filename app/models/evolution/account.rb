module Evolution
  class Account < ApplicationRecord
    belongs_to :tenant

    encrypts :api_key

    validates :tenant_id, uniqueness: true
    validates :url, format: { with: URI::RFC2396_PARSER.make_regexp(%w[http https]) }, allow_blank: true

    def configured?
      url.present? && api_key.present?
    end
  end
end

# == Schema Information
#
# Table name: evolution_accounts
#
#  id                     :bigint           not null, primary key
#  api_key                :text
#  connection_changed_at  :datetime
#  connection_lost_at     :datetime
#  connection_reported_at :datetime
#  connection_status_type :enum
#  health_failed_at       :datetime
#  health_notified_at     :datetime
#  instance_name          :string
#  instance_token         :text
#  url                    :string
#  webhook_token          :text
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  tenant_id              :bigint           not null
#
# Indexes
#
#  index_evolution_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
