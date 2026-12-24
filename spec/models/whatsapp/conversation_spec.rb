require 'rails_helper'

RSpec.describe Whatsapp::Conversation do
  let!(:tenant) { create(:tenant) }
  let(:conversation) { Whatsapp::Inbox.new(tenant).find(tenant.whatsapp_messages.order(:id).last.id) }

  it 'shows the messages from the oldest to the newest, grouped by day' do
    first = create(:whatsapp_message, tenant:, sent_at: Time.zone.local(2026, 12, 9, 23, 50))
    second = create(:whatsapp_message, tenant:, sent_at: Time.zone.local(2026, 12, 10, 8))
    reply = create(:whatsapp_message, :sent, tenant:, sent_at: Time.zone.local(2026, 12, 10, 8))
    create(:whatsapp_message, tenant:, phone: '5511900001111', sender: 'outra@s.whatsapp.net', id: 1, sent_at: Time.zone.local(2026, 12, 10, 9))

    page = conversation.page

    expect(page.by_day).to eq(Date.new(2026, 12, 9) => [first], Date.new(2026, 12, 10) => [second, reply])
    expect(page).not_to be_earlier
  end

  it 'pages back from a message without repeating or skipping any' do
    stub_const('Whatsapp::Conversation::MESSAGES_LIMIT', 2)
    messages = create_list(:whatsapp_message, 5, tenant:, sent_at: Time.zone.local(2026, 12, 10, 8))

    last = conversation.page
    middle = conversation.page(before: last.messages.first)
    first = conversation.page(before: middle.messages.first)

    expect([first, middle, last].flat_map(&:messages)).to eq(messages)
    expect([first, middle, last].map(&:earlier?)).to eq([false, true, true])
  end

  it 'uses the registered contact and formats the phone' do
    contact = create(:copilot_contact, tenant:, name: 'Antonio Ramos', phone: '11988887777')
    create(:whatsapp_message, tenant:, phone: '551188887777')

    expect(conversation).to have_attributes(contact:, name: 'Antonio Ramos', formatted_phone: '(11) 98888-7777', hidden_phone?: false)
  end

  it 'finds only its own messages' do
    other = create(:whatsapp_message, tenant:, phone: '5511900001111')
    create(:whatsapp_message, tenant:)

    expect { conversation.find_message(other.id) }.to raise_error(ActiveRecord::RecordNotFound)
  end
end
