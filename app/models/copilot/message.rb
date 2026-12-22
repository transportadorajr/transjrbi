module Copilot
  class Message < ApplicationRecord
    include SameTenant

    belongs_to :tenant
    belongs_to :conversation
    belongs_to :whatsapp_message, class_name: 'Whatsapp::Message', inverse_of: :copilot_message

    validates :whatsapp_message_id, uniqueness: true
    validates :input_tokens, :output_tokens, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
    validates_same_tenant :conversation, :whatsapp_message
    validate :tools_used_must_be_a_list

    private

    def tools_used_must_be_a_list
      errors.add(:tools_used, :invalid) unless tools_used.is_a?(Array)
    end
  end
end

# == Schema Information
#
# Table name: copilot_messages
#
#  id                  :bigint           not null, primary key
#  error_message       :text
#  input_tokens        :integer
#  output_tokens       :integer
#  tools_used          :jsonb            not null
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  conversation_id     :bigint           not null
#  tenant_id           :bigint           not null
#  whatsapp_message_id :bigint           not null
#
# Indexes
#
#  index_copilot_messages_on_conversation_id      (conversation_id)
#  index_copilot_messages_on_tenant_id            (tenant_id)
#  index_copilot_messages_on_whatsapp_message_id  (whatsapp_message_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (conversation_id => copilot_conversations.id)
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (whatsapp_message_id => whatsapp_messages.id) ON DELETE => cascade
#
