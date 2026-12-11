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

      vehicles = client.vehicles

      expect(vehicles).to eq([Gerensat::Vehicle.new(vehicle)])
      expect(vehicles.first).to have_attributes(code: 3567, plate: 'ABC1D23', status: :active, contract: 'Fixo')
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

      expect(client.vehicles).to eq([Gerensat::Vehicle.new(vehicle)])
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

  describe 'registration endpoints' do
    let(:api_url) { 'https://gerensat.example.test/Api' }
    let(:inserted) { { 'status' => true, 'result' => 'Item inserido com sucesso', 'id' => 3710 } }
    let(:updated) { { 'status' => true, 'result' => 'Item atualizado com sucesso' } }

    before { stub_request(:post, login_url).to_return(login_response('token-1')) }

    def stub_endpoint(path, payload)
      stub_request(:post, "#{api_url}#{path}").to_return(status: 200, body: payload.to_json)
    end

    def expect_requested(path, body)
      expect(WebMock).to have_requested(:post, "#{api_url}#{path}")
        .with(body: body.to_json, headers: { 'Authorization' => 'Bearer token-1', 'Content-Type' => 'application/json' }).once
    end

    describe '#vehicle' do
      it 'posts to the vehicle path with its code and returns the vehicle' do
        stub_endpoint('/veiculo/obter/3598', status: true, result: { cod_veiculo: 3598, placa: 'GIGA', cod_marca: 2 })

        expect(client.vehicle(3598)).to be_a(Gerensat::Vehicle).and have_attributes(code: 3598, plate: 'GIGA', brand_code: 2)
        expect_requested('/veiculo/obter/3598', {})
      end

      it 'refuses a code that is not a number without calling the API' do
        expect { client.vehicle('1/../usuario') }.to raise_error(ArgumentError)
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    describe '#create_vehicle' do
      let(:attributes) do
        {
          plate: 'CBA9991', brand_code: 1, model_code: 1, chassis: 'CHASSI TESTE', renavam: 'RENAVAN TESTE', color: 'Branco',
          year: '2021', city: 'Maringá', state: 'PR', contract: 'Fixo', status: 'Ativo'
        }
      end

      it 'sends the vehicle with the field names of the API and returns the created id' do
        stub_endpoint('/veiculo/adicionar', inserted)

        expect(client.create_vehicle(**attributes, notes: 'Este é um teste'))
          .to be_a(Gerensat::Result).and have_attributes(id: 3710, message: 'Item inserido com sucesso')
        expect_requested('/veiculo/adicionar', {
                           placa: 'CBA9991', cod_marca: 1, cod_modelo: 1, chassi: 'CHASSI TESTE', renavam: 'RENAVAN TESTE', cor: 'Branco',
                           ano: '2021', cidade: 'Maringá', cod_uf: 'PR', contrato: 'Fixo', status: 'Ativo', obs: 'Este é um teste'
                         })
      end

      it 'raises an argument error without calling the API when a required field is missing' do
        expect { client.create_vehicle(**attributes.except(:chassis)) }.to raise_error(ArgumentError, 'missing keywords: chassis')
        expect(WebMock).not_to have_requested(:post, login_url)
      end

      it 'raises an argument error for a field the API does not accept' do
        expect { client.create_vehicle(**attributes, axles: 9) }.to raise_error(ArgumentError, 'unknown keywords: axles')
      end

      it 'raises a request error with the message of the API when it refuses the vehicle' do
        stub_endpoint('/veiculo/adicionar', status: false, result: 'Placa já cadastrada')

        expect { client.create_vehicle(**attributes) }
          .to raise_error(Gerensat::RequestError, 'A Gerensat recusou a requisição em /veiculo/adicionar (HTTP 200): Placa já cadastrada')
      end
    end

    describe '#update_vehicle' do
      it 'sends only the given fields to the vehicle code' do
        stub_endpoint('/veiculo/atualizar/3710', updated)

        expect(client.update_vehicle(3710, status: 'Inativo', notes: 'Este é um teste de update', color: nil))
          .to have_attributes(id: nil, message: 'Item atualizado com sucesso')
        expect_requested('/veiculo/atualizar/3710', { status: 'Inativo', obs: 'Este é um teste de update' })
      end

      it 'accepts the status as a symbol and sends the value of the API' do
        stub_endpoint('/veiculo/atualizar/3710', updated)

        client.update_vehicle(3710, status: :inactive)

        expect_requested('/veiculo/atualizar/3710', { status: 'Inativo' })
      end

      it 'raises an argument error for a status the API does not know' do
        expect { client.update_vehicle(3710, status: :blocked) }.to raise_error(ArgumentError, /invalid value: :blocked/)
        expect(WebMock).not_to have_requested(:post, login_url)
      end

      it 'does not accept the plate, which the API does not update' do
        expect { client.update_vehicle(3710, plate: 'ABC1D23') }.to raise_error(ArgumentError, 'unknown keywords: plate')
      end

      it 'raises an argument error when there is nothing to update' do
        expect { client.update_vehicle(3710) }.to raise_error(ArgumentError, 'no attributes to send')
      end
    end

    describe '#create_driver' do
      let(:attributes) do
        { name: 'Zorro23', cpf: '123456SSS24', mobile: '6627444023', password: '0306', mobile_country_code: 1, phone_country_code: 1 }
      end

      it 'sends the driver with the field names of the API and returns the created id' do
        stub_endpoint('/motorista/adicionar', inserted.merge('id' => 80))

        expect(client.create_driver(**attributes, vehicle_code: 1, nationality: 'Estrangeira')).to have_attributes(id: 80)
        expect_requested('/motorista/adicionar', {
                           nome: 'Zorro23', cpf: '123456SSS24', celular: '6627444023', senha: '0306', cod_codigo_telefone_pais: 1,
                           cod_codigo_telefone_pais_fone: 1, cod_veiculo: 1, nacionalidade: 'Estrangeira'
                         })
      end

      it 'records the request without the password of the driver' do
        stub_endpoint('/motorista/adicionar', inserted)

        client.create_driver(**attributes)

        request = Admin::HttpRequest.gerensat.find_by!(url: "#{api_url}/motorista/adicionar")
        expect(request.request_body).to include('"senha":"[FILTERED]"', '"nome":"Zorro23"')
        expect(request.request_body).not_to include('0306')
      end

      it 'raises an argument error without calling the API when a required field is missing' do
        expect { client.create_driver(**attributes.except(:password)) }.to raise_error(ArgumentError, 'missing keywords: password')
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    describe '#update_driver' do
      it 'sends only the given fields to the driver code without recording the password' do
        stub_endpoint('/motorista/atualizar/80', updated)

        expect(client.update_driver(80, vehicle_code: 1, mobile_country_code: 1, mobile: '45999497219', password: '0306'))
          .to have_attributes(message: 'Item atualizado com sucesso')
        expect_requested('/motorista/atualizar/80', { cod_veiculo: 1, cod_codigo_telefone_pais: 1, celular: '45999497219', senha: '0306' })
        expect(Admin::HttpRequest.gerensat.find_by!(url: "#{api_url}/motorista/atualizar/80").request_body).not_to include('0306')
      end

      it 'does not accept the name, which the API does not update' do
        expect { client.update_driver(80, name: 'Zorro') }.to raise_error(ArgumentError, 'unknown keywords: name')
      end
    end

    describe '#create_brand' do
      it 'sends the name of the brand and returns the created id' do
        stub_endpoint('/marca/adicionar', inserted.merge('id' => 5))

        expect(client.create_brand(name: 'Teste')).to have_attributes(id: 5)
        expect_requested('/marca/adicionar', { nome: 'Teste' })
      end
    end

    describe '#update_brand' do
      it 'sends the new name to the brand code' do
        stub_endpoint('/marca/atualizar/5', updated)

        expect(client.update_brand(5, name: 'Teste 2')).to have_attributes(message: 'Item atualizado com sucesso')
        expect_requested('/marca/atualizar/5', { nome: 'Teste 2' })
      end

      it 'raises an argument error without the name' do
        expect { client.update_brand(5) }.to raise_error(ArgumentError, 'missing keywords: name')
      end
    end

    describe '#vehicle_models' do
      it 'posts to the models path of the brand and returns its models' do
        stub_endpoint('/modelo/listar/2', status: true, result: [{ cod_modelo: 2, nome: 'Indefinido', cod_marca: 2, marca: 'Ferrari' }])

        expect(client.vehicle_models(2)).to contain_exactly(
          an_instance_of(Gerensat::VehicleModel).and(have_attributes(code: 2, name: 'Indefinido', brand_code: 2, brand: 'Ferrari')),
        )
        expect_requested('/modelo/listar/2', {})
      end
    end

    describe '#vehicle_model' do
      it 'posts to the model path with its code and returns the model' do
        stub_endpoint('/modelo/obter/2', status: true, result: { cod_modelo: 2, nome: 'Indefinido', cod_marca: 2, marca: 'Ferrari' })

        expect(client.vehicle_model(2)).to be_a(Gerensat::VehicleModel).and have_attributes(code: 2, name: 'Indefinido', brand: 'Ferrari')
        expect_requested('/modelo/obter/2', {})
      end
    end

    describe '#create_vehicle_model' do
      it 'sends the brand and the name of the model and returns the created id' do
        stub_endpoint('/modelo/adicionar', inserted.merge('id' => 7))

        expect(client.create_vehicle_model(brand_code: 2, name: 'Teste')).to have_attributes(id: 7)
        expect_requested('/modelo/adicionar', { cod_marca: 2, nome: 'Teste' })
      end
    end

    describe '#update_vehicle_model' do
      it 'sends the new name to the model code' do
        stub_endpoint('/modelo/atualizar/7', updated)

        expect(client.update_vehicle_model(7, name: 'Teste 2')).to have_attributes(message: 'Item atualizado com sucesso')
        expect_requested('/modelo/atualizar/7', { nome: 'Teste 2' })
      end

      it 'does not accept the brand, which the API does not update' do
        expect { client.update_vehicle_model(7, brand_code: 3, name: 'Teste 2') }.to raise_error(ArgumentError, 'unknown keywords: brand_code')
      end
    end

    {
      vehicle_options: ['/veiculo/combo', [], { 'id' => 3598, 'label' => 'GIGA' }, Gerensat::Option, { id: 3598, label: 'GIGA' }],
      drivers: ['/motorista/listar', [], { 'cod_motorista' => 80, 'nome' => 'Zorro23' }, Gerensat::Driver, { code: 80, name: 'Zorro23' }],
      driver_options: ['/motorista/combo', [], { 'id' => 80, 'label' => 'Zorro23' }, Gerensat::Option, { id: 80, label: 'Zorro23' }],
      brands: ['/marca/listar', [], { 'cod_marca' => 2, 'nome' => 'Ferrari', 'modelos' => 2 }, Gerensat::Brand, { code: 2, name: 'Ferrari', models_count: 2 }],
      brand_options: ['/marca/combo', [], { 'id' => 2, 'label' => 'Ferrari' }, Gerensat::Option, { id: 2, label: 'Ferrari' }],
      vehicle_model_options: ['/modelo/combo/2', [2], { 'id' => 2, 'label' => 'Indefinido' }, Gerensat::Option, { id: 2, label: 'Indefinido' }],
    }.each do |method, (path, arguments, item, entity_class, attributes)|
      describe "##{method}" do
        it "posts an empty body to #{path} and returns #{entity_class.name.demodulize} objects" do
          stub_endpoint(path, status: true, result: [item])

          expect(client.public_send(method, *arguments)).to contain_exactly(an_instance_of(entity_class).and(have_attributes(attributes)))
          expect_requested(path, {})
        end
      end
    end
  end

  describe '#inspect' do
    it 'hides the password' do
      expect(client.inspect).not_to include('secret!@')
    end
  end
end
