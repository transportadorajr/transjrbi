require 'rails_helper'

RSpec.describe Gerensat::Client do
  let(:client) { described_class.new(username: 'api.test', password: 'secret!@', url: 'https://gerensat.example.test/Api') }
  let(:login_url) { 'https://gerensat.example.test/Api/usuario/login' }
  let(:vehicles_url) { 'https://gerensat.example.test/Api/veiculo/listar' }
  let(:vehicle) { { 'cod_veiculo' => 3567, 'placa' => 'ABC1D23', 'status' => 'Ativo', 'contrato' => 'Fixo' } }
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }

  def login_response(token)
    { status: 200, body: { status: true, result: { token:, expires: '7h' }, id: 1 }.to_json }
  end

  def unauthorized_response
    { status: 401, body: { :status => false, 'result ' => '401 - Unauthorized' }.to_json }
  end

  before { allow(Rails).to receive(:cache).and_return(cache) }

  describe '#vehicles' do
    it 'logs in, sends the token as a bearer and returns the vehicles' do
      stub_request(:post, login_url).to_return(login_response('token-1'))
      stub_request(:post, vehicles_url).to_return(status: 200, body: { status: true, result: [vehicle] }.to_json)

      expect(client.vehicles).to eq([vehicle])
      expect(WebMock).to have_requested(:post, login_url)
        .with(body: { usuario: 'api.test', senha: 'secret!@' }.to_json, headers: { 'Content-Type' => 'application/json' }).once
      expect(WebMock).to have_requested(:post, vehicles_url).with(body: '{}', headers: { 'Authorization' => 'Bearer token-1' }).once
    end

    it 'reuses the cached token on the next calls' do
      stub_request(:post, login_url).to_return(login_response('token-1'))
      stub_request(:post, vehicles_url).to_return(status: 200, body: { status: true, result: [] }.to_json)

      2.times { client.vehicles }

      expect(WebMock).to have_requested(:post, login_url).once
      expect(WebMock).to have_requested(:post, vehicles_url).with(headers: { 'Authorization' => 'Bearer token-1' }).twice
    end

    it 'logs in again and retries once when the cached token is refused' do
      cache.write(described_class::TOKEN_CACHE_KEY, 'expired-token')
      stub_request(:post, login_url).to_return(login_response('token-2'))
      stub_request(:post, vehicles_url).with(headers: { 'Authorization' => 'Bearer expired-token' }).to_return(unauthorized_response)
      stub_request(:post, vehicles_url).with(headers: { 'Authorization' => 'Bearer token-2' })
        .to_return(status: 200, body: { status: true, result: [vehicle] }.to_json)

      expect(client.vehicles).to eq([vehicle])
      expect(cache.read(described_class::TOKEN_CACHE_KEY)).to eq('token-2')
      expect(Admin::HttpRequest.gerensat.where(url: vehicles_url).order(:id).pluck(:status_code, :attempt)).to eq([[401, 1], [200, 2]])
    end

    it 'raises an authentication error when the new token is refused too' do
      stub_request(:post, login_url).to_return(login_response('token-1'))
      stub_request(:post, vehicles_url).to_return(unauthorized_response)

      expect { client.vehicles }.to raise_error(Gerensat::AuthenticationError) { |error| expect(error.status).to eq(401) }
      expect(WebMock).to have_requested(:post, vehicles_url).twice
    end

    it 'raises an authentication error when the login is refused' do
      stub_request(:post, login_url).to_return(status: 401, body: { status: false, result: 'Acesso não autorizado', id: -1 }.to_json)

      expect { client.vehicles }.to raise_error(Gerensat::AuthenticationError, 'A Gerensat recusou o login da integração (HTTP 401).')
      expect(WebMock).not_to have_requested(:post, vehicles_url)
    end

    it 'raises a request error with the message of the API when the status is false' do
      stub_request(:post, login_url).to_return(login_response('token-1'))
      stub_request(:post, vehicles_url).to_return(status: 200, body: { status: false, result: 'Grupo sem veículos' }.to_json)

      expect { client.vehicles }
        .to raise_error(Gerensat::RequestError, 'A Gerensat recusou a requisição em /veiculo/listar (HTTP 200): Grupo sem veículos')
    end

    it 'raises a request error when the response is not JSON' do
      stub_request(:post, login_url).to_return(login_response('token-1'))
      stub_request(:post, vehicles_url).to_return(status: 502, body: '<html>Bad Gateway</html>')

      expect { client.vehicles }.to raise_error(Gerensat::RequestError, %r{A requisição para a Gerensat em /veiculo/listar falhou}) do |error|
        expect(error.status).to eq(502)
      end
    end

    it 'raises a request error when the network fails' do
      stub_request(:post, login_url).to_timeout

      expect { client.vehicles }.to raise_error(Gerensat::RequestError, %r{A requisição para a Gerensat em /usuario/login falhou})
    end

    it 'records every request without the password or the token' do
      stub_request(:post, login_url).to_return(login_response('token-1'))
      stub_request(:post, vehicles_url).to_return(status: 200, body: { status: true, result: [vehicle] }.to_json)

      expect { client.vehicles }.to change(Admin::HttpRequest.gerensat, :count).by(2)

      login, listing = Admin::HttpRequest.gerensat.order(:id).last(2)
      expect(login).to have_attributes(
        url: login_url, status_code: 200, request_body: '{"usuario":"api.test","senha":"[FILTERED]"}',
        response_body: '{"status":true,"result":{"token":"[FILTERED]","expires":"7h"},"id":1}'
      )
      expect(listing).to have_attributes(url: vehicles_url, status_code: 200, trace_id: login.trace_id)
      expect(listing.request_headers['authorization']).to eq('Bearer [FILTERED]')
    end
  end

  describe '#inspect' do
    it 'hides the password' do
      expect(client.inspect).not_to include('secret!@')
    end
  end
end
