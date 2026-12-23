module Copilot
  class Message < ApplicationRecord
    include SameTenant

    belongs_to :tenant
    belongs_to :conversation
    belongs_to :whatsapp_message, class_name: 'Whatsapp::Message', inverse_of: :copilot_message
    belongs_to :reply, class_name: 'Whatsapp::Message', primary_key: :delivery_id, foreign_key: :reply_delivery_id, optional: true, inverse_of: false

    has_many :reply_continuations, -> { order(:id) }, class_name: 'Whatsapp::Message', primary_key: :reply_delivery_id, foreign_key: :first_delivery_id,
                                                      dependent: nil, inverse_of: false

    validates :whatsapp_message_id, uniqueness: true
    validates :input_tokens, :output_tokens, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
    validates_same_tenant :conversation, :whatsapp_message, :reply
    validate :tools_used_must_be_a_list

    scope :by_period, ->(period) { where(created_at: period.first.beginning_of_day..period.last.end_of_day) }

    def answered?
      reply_delivery_id.present?
    end

    def reply_text
      [reply, *reply_continuations].map(&:body).join("\n") if reply
    end

    def question
      case whatsapp_message.content_kind
      when :image then [I18n.t('copilot.history.image'), whatsapp_message.body].compact_blank.join(' ')
      when :audio then transcription.presence || I18n.t('copilot.history.audio')
      when :text then whatsapp_message.body
      else I18n.t('copilot.history.unsupported')
      end
    end

    def register_usage(usage)
      return if usage.nil?

      update!(input_tokens: input_tokens.to_i + usage.input_tokens.to_i, output_tokens: output_tokens.to_i + usage.output_tokens.to_i)
    end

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
#  transcription       :text
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  conversation_id     :bigint           not null
#  reply_delivery_id   :string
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
