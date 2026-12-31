require 'rails_helper'

RSpec.describe Whatsapp::EvolutionProvider do
  let(:client) { instance_double(Evolution::Client) }
  let(:provider) { described_class.new(client) }

  describe '#send_message' do
    it 'returns the common result with the id of the message' do
      allow(client).to receive(:send_text).with(phone: '5511999999999', text: 'Olá!').and_return(Evolution::SentMessage.new(external_id: 'BAE5F2A1'))

      result = provider.send_message(phone: '5511999999999', text: 'Olá!')

      expect(result).to be_a(Whatsapp::Result).and have_attributes(success: true, external_id: 'BAE5F2A1')
    end
  end

  describe '#show_typing' do
    it 'asks the client to show it' do
      allow(client).to receive(:show_typing)

      provider.show_typing(phone: '5511999999999', duration: 2)

      expect(client).to have_received(:show_typing).with(phone: '5511999999999', duration: 2)
    end
  end

  describe '#connection' do
    { 'open' => :open, 'connecting' => :connecting, 'close' => :closed, nil => :closed }.each do |state, status|
      it "converts the state #{state.inspect} to #{status}" do
        allow(client).to receive(:connection_state).and_return(Evolution::ConnectionState.cast({ 'instance' => { 'state' => state } }))

        expect(provider.connection).to be_a(Whatsapp::Connection).and have_attributes(status:)
      end
    end
  end

  describe '#qr_code' do
    it 'returns the common QR code' do
      allow(client).to receive(:qr_code).and_return(Evolution::QrCode.new(code: '2@code'))

      expect(provider.qr_code).to be_a(Whatsapp::QrCode).and have_attributes(code: '2@code')
    end

    it 'has no code when the instance is already connected' do
      allow(client).to receive(:qr_code).and_return(Evolution::QrCode.new(state: :open))

      expect(provider.qr_code.code).to be_nil
    end
  end

  describe '#media' do
    it 'returns the common media' do
      allow(client).to receive(:media).with('3EB0').and_return(Evolution::Media.new(content_type: 'audio/ogg; codecs=opus', base64: 'YXVkaW8='))

      expect(provider.media('3EB0')).to be_a(Whatsapp::Media).and have_attributes(
        mime_type: 'audio/ogg', content: 'audio', size: 5, data_url: 'data:audio/ogg;base64,YXVkaW8=',
      )
    end
  end

  describe '#disconnect' do
    it 'closes the session and returns the common connection' do
      allow(client).to receive(:logout).and_return(Evolution::LogoutResult.new(status: 'SUCCESS'))

      expect(provider.disconnect).to be_a(Whatsapp::Connection).and have_attributes(status: :closed)
      expect(client).to have_received(:logout)
    end
  end

  describe '.incoming_message' do
    let(:instance) { build_stubbed(:evolution_instance) }

    it 'converts the message of the webhook to the common entity' do
      message = Evolution::ReceivedMessage.cast(
        'data' => {
          'key' => { 'id' => '1', 'remoteJid' => '5511999999999@s.whatsapp.net' }, 'pushName' => 'Maria',
          'message' => { 'conversation' => 'Oi' }, 'messageType' => 'conversation', 'messageTimestamp' => 1_765_459_200
        },
      )

      expect(described_class.incoming_message(message, instance:)).to have_attributes(
        provider: :evolution, tenant_id: instance.tenant_id, instance_id: instance.id, external_id: '1', sender: '5511999999999@s.whatsapp.net', phone: '5511999999999',
        sender_name: 'Maria', content_type: 'conversation', body: 'Oi', timestamp: 1_765_459_200
      )
    end
  end
end
