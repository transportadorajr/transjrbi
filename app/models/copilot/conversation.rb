module Copilot
  class Conversation < ApplicationRecord
    include SameTenant

    belongs_to :tenant
    belongs_to :contact

    has_many :messages, dependent: :delete_all

    validates :started_at, :last_activity_at, presence: true
    validates_same_tenant :contact

    scope :expired, -> { where(last_activity_at: ...Whatsapp::Message::RETENTION.ago) }

    def unsummarized_messages
      pending = summarized_at ? messages.where(Message.arel_table[:created_at].gt(summarized_at)) : messages

      pending.order(:created_at, :id)
    end
  end
end

# == Schema Information
#
# Table name: copilot_conversations
#
#  id                     :bigint           not null, primary key
#  attendant_requested_at :datetime
#  last_activity_at       :datetime         not null
#  started_at             :datetime         not null
#  summarized_at          :datetime
#  summary                :text
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  contact_id             :bigint           not null
#  tenant_id              :bigint           not null
#
# Indexes
#
#  index_copilot_conversations_on_contact_id_and_last_activity_at  (contact_id,last_activity_at)
#  index_copilot_conversations_on_tenant_id_and_last_activity_at   (tenant_id,last_activity_at)
#
# Foreign Keys
#
#  fk_rails_...  (contact_id => copilot_contacts.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
