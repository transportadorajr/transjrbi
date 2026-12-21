require 'rails_helper'

RSpec.describe RiverWhatsapp::Client do
  let(:client) { described_class.new(api_token: 'api-token', url: 'https://whatsapp.example.test') }
  let(:status_url) { 'https://whatsapp.example.test/status' }
  let(:send_url) { 'https://whatsapp.example.test/send-message' }

  def send_message
    client.send_message(phone: '5511999999999', text: 'Olá!')
  end

  describe '#connection' do
    it 'returns the state of the WhatsApp session' do
      stub_request(:get, status_url).with(headers: { 'Authorization' => 'Bearer api-token' })
        .to_return(status: 200, body: { status: 'ok', connection: 'open' }.to_json)

      expect(client.connection).to have_attributes(status: :open, open?: true, closed?: false)
    end
  end

  describe '#send_message' do
    it 'sends the phone and the text with the token as a bearer' do
      stub_request(:post, send_url).to_return(status: 200, body: { success: true, message: 'Message sent' }.to_json)

      expect(send_message).to have_attributes(success?: true, message: 'Message sent')
      expect(WebMock).to have_requested(:post, send_url)
        .with(body: { phone: '5511999999999', message: 'Olá!' }, headers: { 'Authorization' => 'Bearer api-token', 'Content-Type' => 'application/json' }).once
    end

    it 'records the request with the token filtered' do
      stub_request(:post, send_url).to_return(status: 200, body: { success: true }.to_json)

      expect { send_message }.to change(Admin::HttpRequest.whatsapp, :count).by(1)
      request = Admin::HttpRequest.last
      expect(request).to have_attributes(http_method: 'POST', url: send_url, status_code: 200)
      expect(request.request_headers['authorization']).to eq('Bearer [FILTERED]')
    end

    it 'raises an unavailable error with the reason when the session is not connected' do
      stub_request(:post, send_url)
        .to_return(status: 500, body: { error: 'Failed to send message', detail: 'WhatsApp session is not connected' }.to_json)

      expect { send_message }.to raise_error(Whatsapp::UnavailableError) { |error|
        expect(error.status).to eq(500)
        expect(error.message).to eq('A API do WhatsApp recusou a requisição em /send-message (HTTP 500): WhatsApp session is not connected')
      }
    end

    it 'raises an unavailable error when the proxy answers without JSON' do
      stub_request(:post, send_url).to_return(status: 502, body: '<html>Bad Gateway</html>')

      expect { send_message }.to raise_error(Whatsapp::UnavailableError, /HTTP 502/)
    end

    it 'raises an unavailable error when the connection is refused' do
      stub_request(:post, send_url).to_raise(Errno::ECONNREFUSED)

      expect { send_message }.to raise_error(Whatsapp::UnavailableError)
    end

    it 'raises an authentication error when the token is refused' do
      stub_request(:post, send_url).to_return(status: 401, body: { error: 'Unauthorized: Invalid token' }.to_json)

      expect { send_message }.to raise_error(Whatsapp::AuthenticationError, 'A API do WhatsApp recusou o token de acesso (HTTP 401).')
    end

    it 'reports a read timeout as an unknown delivery, since the message may have been sent' do
      stub_request(:post, send_url).to_raise(Net::ReadTimeout)

      expect { send_message }.to raise_error(an_instance_of(Whatsapp::UnknownDeliveryError))
    end

    it 'does not report a proxy timeout as unavailable, since the message may have been sent' do
      stub_request(:post, send_url).to_return(status: 504)

      expect { send_message }.to raise_error(an_instance_of(Whatsapp::RequestError))
    end
  end

  describe '#inspect' do
    it 'does not expose the token' do
      expect(client.inspect).to eq('#<RiverWhatsapp::Client url=https://whatsapp.example.test api_token=[FILTERED]>')
    end
  end
end
