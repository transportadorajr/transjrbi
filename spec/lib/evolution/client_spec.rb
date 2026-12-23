require 'rails_helper'

RSpec.describe Evolution::Client do
  let(:client) { described_class.new(api_key: 'instance-token', url: 'https://whatsapp.example.test', instance_name: 'copiloto-jr') }
  let(:send_url) { 'https://whatsapp.example.test/message/sendText/copiloto-jr' }
  let(:state_url) { 'https://whatsapp.example.test/instance/connectionState/copiloto-jr' }
  let(:connect_url) { 'https://whatsapp.example.test/instance/connect/copiloto-jr' }
  let(:sent_payload) do
    {
      key: { remoteJid: '5511999999999@s.whatsapp.net', fromMe: true, id: 'BAE5F2A1' },
      message: { conversation: 'Olá!' }, messageType: 'conversation', status: 'PENDING', instanceId: 'instance-1'
    }
  end

  def send_text
    client.send_text(phone: '5511999999999', text: 'Olá!')
  end

  describe '.for' do
    context 'with a configured account' do
      let!(:account) { create(:evolution_account) }

      it 'uses the URL, the instance and the instance token of the account' do
        stub_request(:get, state_url).to_return(status: 200, body: { instance: { instanceName: 'copiloto-jr', state: 'open' } }.to_json)

        described_class.for(account.tenant).connection_state

        expect(WebMock).to have_requested(:get, state_url).with(headers: { 'apikey' => 'instance-token' }).once
      end
    end

    context 'without an account' do
      let!(:tenant) { create(:tenant) }

      it 'raises a configuration error' do
        expect { described_class.for(tenant) }.to raise_error(Evolution::ConfigurationError) { |error|
          expect(error).to be_a(Whatsapp::ConfigurationError)
          expect(error.message).to eq('Configuração da Evolution API incompleta: falta Token da instância. Configure a integração no menu Integrações.')
        }
      end
    end

    context 'with an account whose instance was not created yet' do
      let!(:account) { create(:evolution_account, instance_token: nil) }

      it 'raises a configuration error' do
        expect { described_class.for(account.tenant) }.to raise_error(Evolution::ConfigurationError, /Token da instância/)
      end
    end
  end

  describe '#send_text' do
    it 'sends the number and the text with the instance token' do
      stub_request(:post, send_url).to_return(status: 201, body: sent_payload.to_json)

      expect(send_text).to have_attributes(
        external_id: 'BAE5F2A1', remote_jid: '5511999999999@s.whatsapp.net', from_me?: true, status: 'PENDING', message_type: 'conversation',
      )
      expect(WebMock).to have_requested(:post, send_url)
        .with(body: { number: '5511999999999', text: 'Olá!' }, headers: { 'apikey' => 'instance-token', 'Content-Type' => 'application/json' }).once
    end

    it 'records the request with the key filtered' do
      stub_request(:post, send_url).to_return(status: 201, body: sent_payload.to_json)

      expect { send_text }.to change(Admin::HttpRequest.evolution, :count).by(1)
      request = Admin::HttpRequest.last
      expect(request).to have_attributes(http_method: 'POST', url: send_url, status_code: 201)
      expect(request.request_headers['apikey']).to eq('[FILTERED]')
    end

    it 'escapes the name of the instance in the path' do
      client = described_class.new(api_key: 'instance-token', url: 'https://whatsapp.example.test', instance_name: 'copiloto jr')
      stub_request(:post, 'https://whatsapp.example.test/message/sendText/copiloto%20jr').to_return(status: 201, body: sent_payload.to_json)

      expect(client.send_text(phone: '5511999999999', text: 'Olá!').external_id).to eq('BAE5F2A1')
    end

    it 'raises a request error with every message of the API, without the phone, when the message is refused' do
      stub_request(:post, send_url).to_return(
        status: 400, body: { status: 400, error: 'Bad Request', response: { message: [{ jid: '5511999999999@s.whatsapp.net', exists: false }] } }.to_json,
      )

      expect { send_text }.to raise_error(an_instance_of(Whatsapp::RequestError)) { |error|
        expect(error.status).to eq(400)
        expect(error.message).to eq(
          'A Evolution API recusou a requisição em /message/sendText/copiloto-jr (HTTP 400): {"jid":"[FILTERED]@s.whatsapp.net","exists":false}',
        )
      }
    end

    it 'raises a request error when the instance does not exist' do
      stub_request(:post, send_url).to_return(
        status: 404, body: { status: 404, error: 'Not Found', response: { message: ['The "copiloto-jr" instance does not exist'] } }.to_json,
      )

      expect { send_text }.to raise_error(an_instance_of(Whatsapp::RequestError), /HTTP 404\): The "copiloto-jr" instance does not exist/)
    end

    it 'raises an unavailable error when the API fails' do
      stub_request(:post, send_url).to_return(
        status: 500, body: { status: 500, error: 'Internal Server Error', response: { message: 'Internal Server Error' } }.to_json,
      )

      expect { send_text }.to raise_error(Whatsapp::UnavailableError) { |error| expect(error.status).to eq(500) }
    end

    it 'raises an unavailable error when the proxy answers without JSON' do
      stub_request(:post, send_url).to_return(status: 502, body: '<html>Bad Gateway</html>')

      expect { send_text }.to raise_error(Whatsapp::UnavailableError, 'A Evolution API recusou a requisição em /message/sendText/copiloto-jr (HTTP 502): -')
    end

    it 'raises an unavailable error when the connection is refused' do
      stub_request(:post, send_url).to_raise(Errno::ECONNREFUSED)

      expect { send_text }.to raise_error(Whatsapp::UnavailableError, %r{A requisição para a Evolution API em /message/sendText/copiloto-jr falhou})
    end

    it 'raises an authentication error when the key is refused' do
      stub_request(:post, send_url).to_return(status: 401, body: { status: 401, error: 'Unauthorized', response: { message: 'Unauthorized' } }.to_json)

      expect { send_text }.to raise_error(Whatsapp::AuthenticationError, 'A Evolution API recusou a chave de acesso (HTTP 401).')
    end

    it 'reports a read timeout as an unknown delivery, since the message may have been sent' do
      stub_request(:post, send_url).to_raise(Net::ReadTimeout)

      expect { send_text }.to raise_error(an_instance_of(Whatsapp::UnknownDeliveryError))
    end

    it 'does not report a proxy timeout as unavailable, since the message may have been sent' do
      stub_request(:post, send_url).to_return(status: 504)

      expect { send_text }.to raise_error(an_instance_of(Whatsapp::RequestError))
    end

    it 'raises a request error when the connection is reset' do
      stub_request(:post, send_url).to_raise(Errno::ECONNRESET)

      expect { send_text }.to raise_error(an_instance_of(Whatsapp::RequestError))
    end
  end

  describe '#connection_state' do
    it 'returns the state of the instance' do
      stub_request(:get, state_url).to_return(status: 200, body: { instance: { instanceName: 'copiloto-jr', state: 'close' } }.to_json)

      expect(client.connection_state).to have_attributes(instance_name: 'copiloto-jr', state: :closed, closed?: true, open?: false)
    end

    it 'raises an authentication error when the key is refused' do
      stub_request(:get, state_url).to_return(status: 401, body: { status: 401, error: 'Unauthorized', response: { message: 'Unauthorized' } }.to_json)

      expect { client.connection_state }.to raise_error(Whatsapp::AuthenticationError)
    end
  end

  describe '#qr_code' do
    let(:qr_payload) { { pairingCode: 'WZYEH1YY', code: '2@y8eK+bjtEjUWy9/FOM', base64: 'data:image/png;base64,iVBORw0KGgo', count: 1 } }

    it 'returns the QR code of the instance' do
      stub_request(:get, connect_url).to_return(status: 200, body: qr_payload.to_json)

      expect(client.qr_code).to have_attributes(
        code: '2@y8eK+bjtEjUWy9/FOM', base64: 'data:image/png;base64,iVBORw0KGgo', pairing_code: 'WZYEH1YY', count: 1, state: nil,
      )
    end

    it 'records the request without the QR code' do
      stub_request(:get, connect_url).to_return(status: 200, body: qr_payload.to_json)

      client.qr_code

      expect(Admin::HttpRequest.last.response_body).not_to match(/WZYEH1YY|y8eK|iVBORw0KGgo/)
    end

    it 'returns the state without a code when the instance is already connected' do
      stub_request(:get, connect_url).to_return(status: 200, body: { instance: { instanceName: 'copiloto-jr', state: 'open' } }.to_json)

      expect(client.qr_code).to have_attributes(code: nil, state: :open, open?: true)
    end

    it 'raises a request error when the API reports an error with a success status' do
      stub_request(:get, connect_url).to_return(status: 200, body: { error: true, message: 'Error: Connection Failure' }.to_json)

      expect { client.qr_code }.to raise_error(
        an_instance_of(Whatsapp::RequestError), 'A Evolution API recusou a requisição em /instance/connect/copiloto-jr (HTTP 200): Error: Connection Failure'
      )
    end

    it 'raises an unavailable error when the API is down' do
      stub_request(:get, connect_url).to_return(status: 503)

      expect { client.qr_code }.to raise_error(Whatsapp::UnavailableError)
    end
  end

  describe '#media' do
    let(:media_url) { 'https://whatsapp.example.test/chat/getBase64FromMediaMessage/copiloto-jr' }

    it 'downloads the media of a message without recording its content' do
      base64 = ['a' * 2.megabytes].pack('m0')
      stub_request(:post, media_url).to_return(
        status: 201, body: { mimetype: 'image/jpeg', base64:, buffer: nil }.to_json, headers: { 'Content-Type' => 'application/json' },
      )

      media = client.media('3EB0')

      expect(media).to have_attributes(content_type: 'image/jpeg', base64:)
      expect(media.inspect).not_to include(base64)
      expect(WebMock).to have_requested(:post, media_url).with(body: { message: { key: { id: '3EB0' } }, convertToMp4: false }).once
      expect(Admin::HttpRequest.last.response_body).to eq('{"mimetype":"image/jpeg","base64":"[FILTERED]","buffer":null}')
    end
  end

  describe '#show_typing' do
    let(:presence_url) { 'https://whatsapp.example.test/chat/sendPresence/copiloto-jr' }

    it 'shows it for the given seconds, in milliseconds' do
      stub_request(:post, presence_url).to_return(status: 201, body: { presence: 'composing' }.to_json)

      expect(client.show_typing(phone: '5511999999999', duration: 1.5)).to have_attributes(presence: 'composing')
      expect(WebMock).to have_requested(:post, presence_url)
        .with(body: { number: '5511999999999', presence: 'composing', delay: 1500 }, headers: { 'apikey' => 'instance-token' }).once
    end
  end

  describe '#logout' do
    let(:logout_url) { 'https://whatsapp.example.test/instance/logout/copiloto-jr' }

    it 'closes the session with the instance token' do
      stub_request(:delete, logout_url).to_return(status: 200, body: { status: 'SUCCESS', error: false }.to_json)

      expect(client.logout).to have_attributes(status: 'SUCCESS')
      expect(WebMock).to have_requested(:delete, logout_url).with(headers: { 'apikey' => 'instance-token' }).once
    end

    it 'raises a request error when the instance is not connected' do
      stub_request(:delete, logout_url).to_return(status: 400, body: { response: { message: ['not connected'] } }.to_json)

      expect { client.logout }.to raise_error(an_instance_of(Whatsapp::RequestError)) { |error| expect(error.status).to eq(400) }
    end
  end

  describe '#inspect' do
    it 'does not expose the key' do
      expect(client.inspect).to eq('#<Evolution::Client url=https://whatsapp.example.test instance_name=copiloto-jr api_key=[FILTERED]>')
    end
  end
end
