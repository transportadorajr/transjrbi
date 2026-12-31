require 'rails_helper'

RSpec.describe Whatsapp::SendMessageCommand do
  let(:client) { instance_double(Whatsapp::Adapter, send_message: true) }
  let!(:tenant) { create(:tenant) }

  before { allow(Whatsapp::Adapter).to receive(:for).and_return(client) }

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

      expect(client).to have_received(:send_message).with(phone: recipient, text: 'Olá!', delivery_id: nil, first_delivery_id: nil)
    end
  end

  [nil, '', '99999-9999', '4911123456789', '+123'].each do |phone|
    it "refuses the phone #{phone.inspect}" do
      expect { described_class.call(phone:, text: 'Olá!', tenant:) }
        .to raise_error(Whatsapp::InvalidMessageError, 'O telefone informado não é válido para o WhatsApp.')
      expect(client).not_to have_received(:send_message)
    end
  end

  context 'with more than one number' do
    let!(:default_instance) { create(:evolution_instance, tenant:) }
    let!(:other_instance) { create(:evolution_instance, tenant:, instance_name: 'motoristas', default_at: nil) }

    it 'sends through the default number of the tenant' do
      described_class.call(phone: '11999999999', text: 'Olá!', tenant:)

      expect(Whatsapp::Adapter).to have_received(:for).with(default_instance).once
    end

    it 'sends through the informed number' do
      described_class.call(phone: '11999999999', text: 'Olá!', instance: other_instance)

      expect(Whatsapp::Adapter).to have_received(:for).with(other_instance).once
    end
  end

  it 'passes the delivery to the adapter, so the attempts of a job share one message' do
    described_class.call(phone: '11999999999', text: 'Olá!', tenant:, delivery_id: 'job-1:2', first_delivery_id: 'job-1')

    expect(client).to have_received(:send_message).with(phone: '5511999999999', text: 'Olá!', delivery_id: 'job-1:2', first_delivery_id: 'job-1')
  end

  it 'raises the error of the adapter' do
    allow(client).to receive(:send_message).and_raise(Whatsapp::UnavailableError)

    expect { described_class.call(phone: '11999999999', text: 'Olá!', tenant:) }.to raise_error(Whatsapp::UnavailableError)
  end

  it 'refuses a blank text' do
    expect { described_class.call(phone: '11999999999', text: ' ', tenant:) }
      .to raise_error(Whatsapp::InvalidMessageError, 'A mensagem do WhatsApp não pode ficar em branco.')
    expect(client).not_to have_received(:send_message)
  end
end
