FactoryBot.define do
  factory :copilot_message, class: 'Copilot::Message' do
    conversation factory: :copilot_conversation
    tenant { conversation.tenant }
    whatsapp_message { association(:whatsapp_message, tenant:) }
  end
end
