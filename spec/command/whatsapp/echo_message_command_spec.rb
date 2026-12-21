require 'rails_helper'

RSpec.describe Whatsapp::EchoMessageCommand do
  let!(:tenant) { create(:tenant, whatsapp_provider_type: :evolution) }

  def message(**attributes)
    build(:whatsapp_message, tenant:, provider_type: :evolution, phone: '5511999999999', body: 'Oi', **attributes)
  end

  context 'with the echo on', flipper: { evolution_echo: :tenant } do
    it 'answers with the received text' do
      described_class.call(message)

      expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(phone: '+5511999999999', text: 'recebi: Oi', tenant_id: tenant.id).once
    end

    it 'does not answer without phone or text, nor a message of river-whatsapp' do
      [{ phone: nil }, { body: nil }, { provider_type: :river_whatsapp }].each { |attributes| described_class.call(message(**attributes)) }

      expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
    end

    it 'does not answer when the tenant sends through river-whatsapp' do
      tenant.update!(whatsapp_provider_type: :river_whatsapp)
      described_class.call(message)

      expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
    end
  end

  it 'does not answer with the echo off' do
    described_class.call(message)

    expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
  end
end
