require 'rails_helper'

RSpec.describe Whatsapp::Adapter do
  let!(:instance) { create(:evolution_instance) }
  let(:tenant) { instance.tenant }
  let(:adapter) { described_class.for(instance) }

  describe '#send_message' do
    let(:send_url) { 'https://whatsapp.example.test/message/sendText/copiloto-jr' }
    let(:accepted) { { status: 201, body: { key: { id: 'BAE5F2A1' }, status: 'PENDING' }.to_json } }

    def send_message(**)
      adapter.send_message(phone: '5511999999999', text: 'Olá!', **)
    end

    it 'sends through the instance of the tenant and records the message as sent' do
      stub_request(:post, send_url).to_return(accepted)

      freeze_time do
        expect { expect(send_message).to have_attributes(success: true, external_id: 'BAE5F2A1') }.to change(Whatsapp::Message.sent, :count).by(1)

        expect(Whatsapp::Message.last).to have_attributes(
          tenant:, evolution_instance: instance, origin_type: 'system', provider_type: 'evolution', status_type: 'sent', external_id: 'BAE5F2A1', phone: '5511999999999', body: 'Olá!',
          content_type: 'conversation', error_message: nil, sent_at: Time.current
        )
      end
      expect(WebMock).to have_requested(:post, send_url).with(headers: { 'apikey' => 'instance-token' }).once
    end

    it 'records the message as pending before calling the provider' do
      stub_request(:post, send_url).to_return do
        expect(Whatsapp::Message.last).to have_attributes(status_type: 'pending', phone: '5511999999999', body: 'Olá!')
        accepted
      end

      send_message

      expect(WebMock).to have_requested(:post, send_url).once
    end

    it 'records a refused message as failed with the error' do
      stub_request(:post, send_url).to_return(status: 400, body: { status: 400, error: 'Bad Request' }.to_json)

      expect { send_message }.to raise_error(Whatsapp::RequestError).and change(Whatsapp::Message.sent, :count).by(1)
      expect(Whatsapp::Message.last).to have_attributes(provider_type: 'evolution', status_type: 'failed', error_message: be_present)
    end

    it 'records a message as unknown when the read times out' do
      stub_request(:post, send_url).to_raise(Net::ReadTimeout)

      expect { send_message }.to raise_error(Whatsapp::UnknownDeliveryError).and change(Whatsapp::Message.sent, :count).by(1)
      expect(Whatsapp::Message.last).to have_attributes(provider_type: 'evolution', status_type: 'unknown')
    end

    it 'keeps a single message across the attempts of the same delivery' do
      stub_request(:post, send_url).to_return({ status: 503 }, accepted)

      expect { send_message(delivery_id: 'job-1') }.to raise_error(Whatsapp::UnavailableError)
      expect(Whatsapp::Message.last).to have_attributes(status_type: 'failed', delivery_id: 'job-1')

      expect { send_message(delivery_id: 'job-1') }.not_to change(Whatsapp::Message, :count)
      expect(Whatsapp::Message.last).to have_attributes(status_type: 'sent', error_message: nil)
    end

    context 'with a number whose instance was not created yet' do
      let!(:other_instance) { create(:evolution_instance, instance_token: nil) }

      it 'refuses to send the message, as it does without a number' do
        [other_instance, nil].each do |sender|
          expect { described_class.for(sender).send_message(phone: '5511999999999', text: 'Olá!') }
            .to raise_error(Whatsapp::ConfigurationError).and not_change(Whatsapp::Message, :count)
        end
      end
    end
  end

  describe '#show_typing' do
    it 'asks the instance to show it' do
      request = stub_request(:post, 'https://whatsapp.example.test/chat/sendPresence/copiloto-jr').to_return(status: 201, body: '{}')

      adapter.show_typing(phone: '5511999999999', duration: 2)

      expect(request).to have_been_requested.once
    end
  end

  describe '#receive_message' do
    let(:incoming_message) do
      Whatsapp::IncomingMessage.new(
        external_id: '3EB0C767D26A1D8F5B4A', sender: '5511999999999@s.whatsapp.net', phone: '5511999999999', sender_name: 'Maria',
        content_type: 'conversation', body: 'Olá!', timestamp: 1_765_459_200
      )
    end

    it 'records a received message once, with the tenant and the provider' do
      expect { 2.times { adapter.receive_message(incoming_message) } }.to change(Whatsapp::Message.received, :count).by(1)

      expect(Whatsapp::Message.last).to have_attributes(
        tenant:, evolution_instance: instance, origin_type: nil, provider_type: 'evolution', status_type: nil, external_id: '3EB0C767D26A1D8F5B4A',
        sender: '5511999999999@s.whatsapp.net', body: 'Olá!', sent_at: Time.zone.at(1_765_459_200)
      )
    end

    context 'with the same message in the history of the removed gateway' do
      let!(:old_message) { create(:whatsapp_message, tenant:, sender: incoming_message.sender, external_id: incoming_message.external_id) }

      before { Whatsapp::Message.where(id: old_message.id).update_all("provider_type = 'river_whatsapp'") }

      it 'records the one of the Evolution API, so the Copiloto can answer it' do
        expect(adapter.receive_message(incoming_message)).to be_previously_new_record
      end
    end

    context 'with another number of the tenant' do
      let!(:team_instance) { create(:evolution_instance, :team, tenant:) }

      it 'records the same message once for each number' do
        messages = [instance, team_instance].map do |receiver|
          Array.new(2) { described_class.for(receiver).receive_message(incoming_message) }.uniq.sole
        end

        expect(messages.map(&:evolution_instance)).to eq([instance, team_instance])
        expect(Whatsapp::Message.count).to eq(2)
      end
    end

    context 'with another tenant' do
      let!(:other_instance) { create(:evolution_instance) }
      let(:other_tenant) { other_instance.tenant }

      it 'records the same message once for each tenant' do
        expect { [instance, other_instance].each { |receiver| described_class.for(receiver).receive_message(incoming_message) } }
          .to change(tenant.whatsapp_messages, :count).by(1).and change(other_tenant.whatsapp_messages, :count).by(1)
      end
    end
  end
end
