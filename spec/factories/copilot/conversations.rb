FactoryBot.define do
  factory :copilot_conversation, class: 'Copilot::Conversation' do
    contact factory: :copilot_contact
    tenant { contact.tenant }
    started_at { Time.current }
    last_activity_at { started_at }
  end
end
