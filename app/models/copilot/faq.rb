module Copilot
  class Faq < ApplicationRecord
    include Activatable

    belongs_to :tenant

    validates :question, :answer, presence: true
  end
end

# == Schema Information
#
# Table name: copilot_faqs
#
#  id           :bigint           not null, primary key
#  activated_at :datetime
#  answer       :text             not null
#  category     :string
#  question     :text             not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  tenant_id    :bigint           not null
#
# Indexes
#
#  index_copilot_faqs_on_tenant_id  (tenant_id)
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
