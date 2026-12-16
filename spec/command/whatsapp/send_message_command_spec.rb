require 'rails_helper'

RSpec.describe Whatsapp::SendMessageCommand do
  let(:client) { instance_double(Whatsapp::Client, send_message: true) }
  let!(:account) { create(:whatsapp_account, api_token: 'shared-token', url: 'https://whatsapp.example.test') }
  let(:tenant) { account.tenant }

  before { allow(Whatsapp::Client).to receive(:new).and_return(client) }

  {
    '(11) 99999-9999' => '5511999999999',
    '(11) 3333-4444' => '551133334444',
    '(55) 99999-9999' => '5555999999999',
    '5511999999999' => '5511999999999',
    '+55 11 99999-9999' => '5511999999999',
    '+54 9 11 1234-5678' => '5491112345678',
  }.each do |phone, recipient|
    it "sends the message for #{phone} to #{recipient}" do
      described_class.call(phone:, text: ' Olá! ', tenant:)

      expect(client).to have_received(:send_message).with(phone: recipient, text: 'Olá!')
    end
  end

  [nil, '', '99999-9999', '4911123456789', '+123'].each do |phone|
    it "refuses the phone #{phone.inspect}" do
      expect { described_class.call(phone:, text: 'Olá!', tenant:) }
        .to raise_error(Whatsapp::InvalidMessageError, 'O telefone informado não é válido para o WhatsApp.')
      expect(client).not_to have_received(:send_message)
    end
  end

  context 'with a registered device' do
    let!(:device) { create(:whatsapp_device, api_token: 'device-token', user: create(:user, tenant:)) }

    it 'sends through the device and records the sent message' do
      freeze_time do
        expect { described_class.call(phone: '11999999999', text: 'Olá!', device:) }.to change(Whatsapp::Message, :count).by(1)

        expect(Whatsapp::Client).to have_received(:new).with(api_token: 'device-token', url: 'https://whatsapp.example.test')
        expect(Whatsapp::Message.last).to have_attributes(device:, direction_type: 'sent', phone: '5511999999999', body: 'Olá!', sent_at: Time.current)
      end
    end
  end

  it 'sends the message from the shared number of the account of the tenant' do
    described_class.call(phone: '11999999999', text: 'Olá!', tenant:)

    expect(Whatsapp::Client).to have_received(:new).with(api_token: 'shared-token', url: 'https://whatsapp.example.test')
  end

  it 'refuses to send without the account of the tenant' do
    expect { described_class.call(phone: '11999999999', text: 'Olá!', tenant: create(:tenant)) }.to raise_error(Whatsapp::ConfigurationError)
    expect(client).not_to have_received(:send_message)
  end

  it 'does not record a message that was not sent' do
    allow(client).to receive(:send_message).and_raise(Whatsapp::UnavailableError)

    expect { expect { described_class.call(phone: '11999999999', text: 'Olá!', tenant:) }.to raise_error(Whatsapp::UnavailableError) }
      .not_to change(Whatsapp::Message, :count)
  end

  context 'with a disconnected device' do
    let!(:device) { create(:whatsapp_device, :disconnected) }

    it 'refuses to send the message' do
      expect { described_class.call(phone: '11999999999', text: 'Olá!', device:) }
        .to raise_error(Whatsapp::DisconnectedDeviceError, 'O dispositivo do WhatsApp está desconectado.')
      expect(client).not_to have_received(:send_message)
    end
  end

  it 'refuses a blank text' do
    expect { described_class.call(phone: '11999999999', text: ' ', tenant:) }
      .to raise_error(Whatsapp::InvalidMessageError, 'A mensagem do WhatsApp não pode ficar em branco.')
    expect(client).not_to have_received(:send_message)
  end
end
