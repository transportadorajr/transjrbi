require 'rails_helper'

RSpec.describe Whatsapp::Inbox do
  let!(:tenant) { create(:tenant) }

  def conversations(*filters)
    inbox = described_class.new(tenant)

    inbox.conversations(inbox.latest_messages(*filters).to_a)
  end

  def message(*, **)
    create(:whatsapp_message, *, tenant:, **)
  end

  describe 'grouping' do
    it 'lists each person once, the most recent first' do
      message(phone: '5511988887777', body: 'Primeira', sent_at: 3.hours.ago)
      message(:sent, phone: '5511988887777', body: 'Resposta', sent_at: 2.hours.ago)
      message(phone: '5511977776666', body: 'Outra pessoa', sent_at: 1.hour.ago)

      expect(conversations.map { |item| [item.key, item.last_message.body] }).to eq([['5511977776666', 'Outra pessoa'], %w[5511988887777 Resposta]])
    end

    it 'joins the messages of a mobile with and without the ninth digit' do
      message(phone: '551188887777', body: 'Sem o nono', sent_at: 2.hours.ago)
      message(:sent, phone: '5511988887777', body: 'Com o nono', sent_at: 1.hour.ago)

      expect(conversations.map(&:key)).to eq(['5511988887777'])
    end

    it 'does not add the ninth digit to a landline or to a foreign phone' do
      message(phone: '551133334444')
      message(phone: '15551234567')

      expect(conversations.map(&:key)).to contain_exactly('551133334444', '15551234567')
    end

    it 'finds the same key in the database and in Ruby' do
      %w[551188887777 5511988887777 551133334444 15551234567].each { |phone| message(phone:) }
      message(phone: nil, sender: '123@lid')

      expect(Whatsapp::Message.pluck(:id, Whatsapp::Message::CONVERSATION_KEY)).to match_array(Whatsapp::Message.all.map { |item| [item.id, item.conversation_key] })
    end

    it 'keeps a sender without phone in its own conversation' do
      message(phone: nil, sender: '123@lid', sender_name: 'Zeca')

      expect(conversations.first).to have_attributes(key: '123@lid', name: 'Zeca', hidden_phone?: true, formatted_phone: nil)
    end

    it 'ignores the other tenants and the history of the removed gateway' do
      create(:whatsapp_message)
      private_message = message(body: 'Conversa privada')
      private_message.update_column(:provider_type, nil)

      expect(conversations).to be_empty
      expect { described_class.new(tenant).find(private_message.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe 'names' do
    it 'prefers the name of the contact and falls back to the last name on WhatsApp' do
      create(:copilot_contact, tenant:, name: 'Antonio Ramos', phone: '11988887777')
      message(phone: '551188887777', sender_name: 'Toninho')
      message(phone: '5511977776666', sender_name: 'Nome antigo', sent_at: 2.days.ago)
      message(phone: '5511977776666', sender_name: 'Nome novo', sent_at: 1.day.ago)
      message(:sent, phone: '5511966665555', sent_at: 3.days.ago)

      expect(conversations.map(&:name)).to eq(['Antonio Ramos', 'Nome novo', nil])
    end
  end

  describe 'filters' do
    let(:messages) { described_class.new(tenant).messages }
    let!(:antonio) { message(phone: '5511988887777', sender_name: 'Toninho', sent_at: Time.zone.local(2026, 12, 1, 23, 30)) }
    let!(:maria) { message(phone: '5511977776666', sender_name: 'Maria', sent_at: Time.zone.local(2026, 12, 10, 9)) }

    before { create(:copilot_contact, tenant:, name: 'Antonio Ramos', phone: '11988887777') }

    it 'searches by the name of the contact of the tenant and by the name on WhatsApp' do
      create(:copilot_contact, name: 'Carlos de Outra', phone: '11977776666')

      expect(conversations(messages.by_search('ramos')).map(&:last_message)).to eq([antonio])
      expect(conversations(messages.by_search(' TONINHO ')).map(&:last_message)).to eq([antonio])
      expect(conversations(messages.by_search('mar')).map(&:last_message)).to eq([maria])
      expect(conversations(messages.by_search('carlos'))).to be_empty
      expect(conversations(messages.by_search('a%'))).to be_empty
    end

    it 'searches by the phone as it is written on the screen, with or without the ninth digit' do
      expect(conversations(messages.by_search('(11) 98888-7777')).map(&:last_message)).to eq([antonio])
      expect(conversations(messages.by_search('(11) 8888-7777')).map(&:last_message)).to eq([antonio])
      expect(conversations(messages.by_search('7776666')).map(&:last_message)).to eq([maria])
      expect(conversations(messages.by_search('--'))).to be_empty
    end

    it 'filters by the whole days of the period and still shows the last message of the conversation' do
      reply = message(:sent, phone: '5511988887777', sent_at: Time.zone.local(2026, 12, 20, 9))

      expect(conversations(messages.by_sent_from('2026-12-01').by_sent_until('2026-12-01')).map(&:last_message)).to eq([reply])
      expect(conversations(messages.by_sent_from('2026-12-21'))).to be_empty
      expect(conversations(messages.by_sent_from('invalid').by_sent_until('')).size).to eq(2)
    end

    it 'keeps only the conversations with a delivery error or an error of the Copiloto' do
      message(:sent, phone: '5511977776666', status_type: 'failed', error_message: 'HTTP 400', sent_at: Time.zone.local(2026, 12, 9))
      message(phone: '5511955554444', sent_at: Time.zone.local(2026, 12, 11))
      expect(conversations(messages.with_error).map(&:key)).to eq(['5511977776666'])

      create(:copilot_message, conversation: create(:copilot_conversation, contact: tenant.copilot_contacts.first), whatsapp_message: antonio, error_message: 'Falhou')
      expect(conversations(messages.with_error).map(&:key)).to eq(%w[5511977776666 5511988887777])
      expect(conversations.map(&:with_error?)).to eq([false, true, true])
    end

    it 'combines the search of a person with the error of another message' do
      message(:sent, phone: '5511988887777', status_type: 'failed', sent_at: Time.zone.local(2026, 12, 2))

      expect(conversations(messages.by_search('toninho'), messages.with_error).map(&:key)).to eq(['5511988887777'])
      expect(conversations(messages.by_search('maria'), messages.with_error)).to be_empty
    end
  end
end
