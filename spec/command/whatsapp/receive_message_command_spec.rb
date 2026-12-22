require 'rails_helper'

RSpec.describe Whatsapp::ReceiveMessageCommand do
  let!(:tenant) { create(:tenant) }
  let(:payload) do
    {
      'id' => '3EB0C767D26A1D8F5B4A', 'from' => '5511999999999@s.whatsapp.net', 'phone' => '5511999999999',
      'pushName' => 'Maria', 'type' => 'conversation', 'text' => 'Olá!', 'timestamp' => 1_765_459_200,
      'tenantId' => tenant.id
    }
  end

  it 'stores the message' do
    expect { described_class.call(payload) }.to change(Whatsapp::Message, :count).by(1)
    expect(Whatsapp::Message.last).to have_attributes(
      external_id: '3EB0C767D26A1D8F5B4A', sender: '5511999999999@s.whatsapp.net', phone: '5511999999999',
      sender_name: 'Maria', content_type: 'conversation', body: 'Olá!', sent_at: Time.zone.at(1_765_459_200), tenant:
    )
  end

  it 'returns the stored message when the same one is received again' do
    message = described_class.call(payload)

    expect { expect(described_class.call(payload)).to eq(message) }.not_to change(Whatsapp::Message, :count)
  end

  context 'with registered devices' do
    let!(:devices) { create_list(:whatsapp_device, 2) }

    it 'stores the message in the device that received it' do
      expect { devices.each { |device| described_class.call(payload.merge('clientId' => device.external_id)) } }
        .to change(Whatsapp::Message.received, :count).by(2)
      expect(Whatsapp::Message.order(:id).map(&:device)).to eq(devices)
      expect(Whatsapp::Message.order(:id).map(&:tenant)).to eq(devices.map(&:tenant))
    end
  end

  it 'refuses a message of the shared number without a tenant' do
    expect { described_class.call(payload.except('tenantId')) }
      .to raise_error(ActiveRecord::RecordInvalid).and not_change(Whatsapp::Message, :count)
  end

  context 'with the tenant of the account that received it on the shared number' do
    it 'stores the message in the tenant' do
      message = described_class.call(payload)

      expect(message).to have_attributes(tenant:, device: nil, provider_type: 'river_whatsapp', status_type: nil)
    end
  end

  context 'when the tenant sends through the Evolution API' do
    let!(:tenant) { create(:tenant, whatsapp_provider_type: :evolution) }

    it 'keeps river-whatsapp as the provider of the message it delivered' do
      expect(described_class.call(payload)).to have_attributes(tenant:, provider_type: 'river_whatsapp')
    end
  end

  context 'with a message delivered by the Evolution API' do
    let!(:tenant) { create(:tenant, whatsapp_provider_type: :evolution) }
    let(:evolution_payload) { payload.merge('provider' => 'evolution') }

    it 'stores the message with its provider, without answering it while the AI is not configured' do
      expect(described_class.call(evolution_payload)).to have_attributes(tenant:, provider_type: 'evolution', device: nil)
      expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
    end

    context 'with the AI configured' do
      let!(:open_ai_account) { create(:open_ai_account, tenant:) }

      it 'answers only the first delivery of the message' do
        expect { 2.times { described_class.call(evolution_payload) } }.to change(Whatsapp::Message, :count).by(1)
        expect(Copilot::AnswerMessageJob).to have_been_enqueued.with(Whatsapp::Message.last.id).once
      end

      it 'does not answer a hidden phone nor a message of river-whatsapp' do
        described_class.call(evolution_payload.merge('from' => '123@lid', 'phone' => nil))
        described_class.call(payload)

        expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
      end

      it 'does not keep the message when the answer cannot be enqueued, so the job can store it again' do
        allow(Copilot::AnswerMessageJob).to receive(:perform_later).and_raise(ActiveJob::EnqueueError)

        expect { described_class.call(evolution_payload) }.to raise_error(ActiveJob::EnqueueError).and not_change(Whatsapp::Message, :count)
      end
    end
  end

  it 'stores a media message without phone, text and timestamp' do
    freeze_time do
      message = described_class.call(payload.merge('from' => '123@lid', 'phone' => nil, 'type' => 'audioMessage', 'text' => nil, 'timestamp' => nil))

      expect(message).to have_attributes(sender: '123@lid', phone: nil, content_type: 'audioMessage', body: nil, sent_at: Time.current)
    end
  end
end
