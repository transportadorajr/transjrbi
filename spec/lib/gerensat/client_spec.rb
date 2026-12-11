require 'rails_helper'

RSpec.describe Gerensat::Client do
  let(:client) { described_class.new(username: 'api.test', password: 'secret!@', url: 'https://gerensat.example.test/Api') }
  let(:login_url) { 'https://gerensat.example.test/Api/usuario/login' }
  let(:vehicles_url) { 'https://gerensat.example.test/Api/veiculo/listar' }
  let(:vehicle) { { 'cod_veiculo' => 3567, 'placa' => 'ABC1D23', 'status' => 'Ativo', 'contrato' => 'Fixo' } }
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }
  let(:api_url) { 'https://gerensat.example.test/Api' }
  let(:inserted) { { 'status' => true, 'result' => 'Item inserido com sucesso', 'id' => 3710 } }
  let(:updated) { { 'status' => true, 'result' => 'Item atualizado com sucesso' } }

  def login_response(token)
    { status: 200, body: { status: true, result: { token:, expires: '7h' }, id: 1 }.to_json }
  end

  def unauthorized_response
    { status: 401, body: { :status => false, 'result ' => '401 - Unauthorized' }.to_json }
  end

  def stub_endpoint(path, payload)
    stub_request(:post, "#{api_url}#{path}").to_return(status: 200, body: payload.to_json)
  end

  def expect_requested(path, body)
    expect(WebMock).to have_requested(:post, "#{api_url}#{path}")
      .with(headers: { 'Authorization' => 'Bearer token-1', 'Content-Type' => 'application/json' }) { |request| JSON.parse(request.body) == body.as_json }
      .once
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
    before { stub_request(:post, login_url).to_return(login_response('token-1')) }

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

  describe 'temperature range endpoints' do
    let(:range) { { 'cod_faixa_temperatura' => 2, 'nome' => 'Congelado -20 ~ -17', 'cliente' => 'Ca2soft - Dev', 'minimo' => -20, 'maximo' => -17, 'delay' => 1 } }
    let(:attributes) { { name: 'Teste 23', minimum: -2.5, maximum: 2, delay: 0 } }

    before { stub_request(:post, login_url).to_return(login_response('token-1')) }

    describe '#temperature_ranges' do
      it 'posts an empty body and returns the temperature ranges' do
        stub_endpoint('/temperatura_faixa/listar', status: true, result: [range])

        expect(client.temperature_ranges).to contain_exactly(
          an_instance_of(Gerensat::TemperatureRange).and(
            have_attributes(code: 2, name: 'Congelado -20 ~ -17', customer: 'Ca2soft - Dev', minimum: -20.0, maximum: -17.0, delay: 1),
          ),
        )
        expect_requested('/temperatura_faixa/listar', {})
      end
    end

    describe '#temperature_range' do
      it 'posts to the temperature range path with its code and returns the range' do
        stub_endpoint('/temperatura_faixa/obter/2', status: true, result: range)

        expect(client.temperature_range(2)).to be_a(Gerensat::TemperatureRange).and have_attributes(code: 2, minimum: -20.0)
        expect_requested('/temperatura_faixa/obter/2', {})
      end
    end

    describe '#create_temperature_range' do
      it 'sends the range with the field names of the API and returns the created id' do
        stub_endpoint('/temperatura_faixa/adicionar', inserted.merge('id' => 12))

        expect(client.create_temperature_range(**attributes)).to have_attributes(id: 12, message: 'Item inserido com sucesso')
        expect_requested('/temperatura_faixa/adicionar', { nome: 'Teste 23', minimo: -2.5, maximo: 2.0, delay: 0 })
      end

      it 'raises an argument error without calling the API when a required field is missing' do
        expect { client.create_temperature_range(**attributes.except(:delay)) }.to raise_error(ArgumentError, 'missing keywords: delay')
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    describe '#update_temperature_range' do
      it 'sends every field of the range to its code' do
        stub_endpoint('/temperatura_faixa/atualizar/12', updated)

        expect(client.update_temperature_range(12, **attributes)).to have_attributes(message: 'Item atualizado com sucesso')
        expect_requested('/temperatura_faixa/atualizar/12', { nome: 'Teste 23', minimo: -2.5, maximo: 2.0, delay: 0 })
      end

      it 'raises an argument error when only part of the range is sent, since the API replaces every field' do
        expect { client.update_temperature_range(12, name: 'Teste 24') }.to raise_error(ArgumentError, 'missing keywords: minimum, maximum, delay')
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    describe '#temperature_range_options' do
      it 'posts an empty body and returns the options' do
        stub_endpoint('/temperatura_faixa/combo', status: true, result: [{ id: 2, label: 'Congelado -20 ~ -17' }])

        expect(client.temperature_range_options).to contain_exactly(have_attributes(id: 2, label: 'Congelado -20 ~ -17'))
        expect_requested('/temperatura_faixa/combo', {})
      end
    end
  end

  describe 'trip endpoints' do
    let(:trip) do
      {
        'veiculo' => { 'ano' => '2026', 'frota' => '123', 'marca' => 'Scania', 'placa' => 'AAA0A00', 'modelo' => 'R440 6X4', 'cod_veiculo' => 1 },
        'rastreador' => { 'cb' => '000000', 'sistema' => 'Sascar', 'cod_rastreador' => 0 },
        'motorista' => { 'cpf' => '111.111.111-11', 'nome' => 'motorista teste', 'contrato' => 'Indefinido', 'cod_motorista' => 1 },
        'pgr' => { 'cod_pgr' => 1, 'nome' => 'exemplo PGR' },
        'carga' => { 'valor' => 100_000, 'cv' => 'Carregado' },
        'viagem' => {
          'itinerario' => 'Cascavel – Toledo: Exemplo',
          'pontos_passagem' => [{ 'lat' => '-11.11111', 'lng' => '-22.222222', 'nome' => 'PASSAGEM TOLEDO', 'raio' => '5000' }],
          'cv' => 'Carregado', 'distancia' => 50_000, 'data_solicitacao' => '2026-01-01 00:00:01',
          'temperatura_faixa' => { 'cod_faixa_temperatura1' => 1, 'nome1' => '-29°C / -21°C | 60 min' }, 'cod_viagem' => 1
        },
      }
    end

    before { stub_request(:post, login_url).to_return(login_response('token-1')) }

    describe '#trips' do
      it 'returns the active trips with the vehicle, driver, cargo and waypoints mapped' do
        stub_endpoint('/viagens/listar', status: true, result: [trip])

        trips = client.trips

        expect(trips).to contain_exactly(an_instance_of(Gerensat::Trip))
        expect(trips.first).to have_attributes(
          code: 1, itinerary: 'Cascavel – Toledo: Exemplo', load_status: :loaded, distance: 50_000,
          requested_at: Time.zone.local(2026, 1, 1, 0, 0, 1)
        )
        expect(trips.first.vehicle).to have_attributes(code: 1, plate: 'AAA0A00', brand: 'Scania', fleet: '123')
        expect(trips.first.driver).to have_attributes(code: 1, name: 'motorista teste', cpf: '111.111.111-11')
        expect(trips.first.tracker).to have_attributes(code: 0, serial: '000000', system: 'Sascar')
        expect(trips.first.risk_plan).to have_attributes(code: 1, name: 'exemplo PGR')
        expect(trips.first.cargo).to have_attributes(value: BigDecimal('100000'), status: :loaded)
        expect(trips.first.temperature_range).to have_attributes(code: 1, name: '-29°C / -21°C | 60 min')
        expect(trips.first.waypoints).to contain_exactly(
          have_attributes(name: 'PASSAGEM TOLEDO', latitude: -11.11111, longitude: -22.222222, radius: '5000'),
        )
        expect_requested('/viagens/listar', {})
      end
    end

    describe '#trip' do
      it 'returns the single trip the API wraps in a list' do
        stub_endpoint('/viagens/obter/1', status: true, result: [trip])

        expect(client.trip(1)).to be_a(Gerensat::Trip).and have_attributes(code: 1, itinerary: 'Cascavel – Toledo: Exemplo')
        expect_requested('/viagens/obter/1', {})
      end

      it 'returns nil when the API finds no trip' do
        stub_endpoint('/viagens/obter/99', status: true, result: [])

        expect(client.trip(99)).to be_nil
      end
    end

    describe '#trip_temperatures' do
      it 'returns the sensors of the active trips' do
        stub_endpoint('/viagens/temperatura/lista', status: true, result: [{
                        dh: '2026-01-01 00:00:01', ign: 'Ligado', lat: -11.1111, lng: -22.2222, pos: '14.58Km CASCAVEL-PR', ref: '',
                        st1: { faixa: { id: 12, max: -11, min: -21, nome: '-21°C / -11°C | 60 min' }, valor: -6, status: 'Fora' },
                        st2: { faixa: { id: 1, max: 0, min: 0, nome: 'Indefinido 0º ~ 0º' }, valor: nil, status: 'Indefinido' },
                        vel: 69, placa: 'AAA0A00', motorista: 'Nome motorista', cod_veiculo: 1, cod_motorista: 1
                      }])

        temperature = client.trip_temperatures.sole

        expect(temperature).to have_attributes(
          recorded_at: Time.zone.local(2026, 1, 1, 0, 0, 1), ignition: 'Ligado', position: '14.58Km CASCAVEL-PR', speed: 69,
          plate: 'AAA0A00', driver: 'Nome motorista', vehicle_code: 1, driver_code: 1, sensor3: nil
        )
        expect(temperature.sensor1).to have_attributes(range_code: 12, range_minimum: -21.0, range_maximum: -11.0, value: -6.0, status: 'Fora')
        expect(temperature.sensor2).to have_attributes(range_code: 1, value: nil, status: 'Indefinido')
        expect_requested('/viagens/temperatura/lista', {})
      end
    end

    describe '#update_trip_temperature_range' do
      it 'sends the new temperature range to the trip code' do
        stub_endpoint('/viagens/temperatura/atualizarFaixa/1', status: true, result: 'Faixa de temperatura atualizada com sucesso!')

        expect(client.update_trip_temperature_range(1, temperature_range_code: 2))
          .to have_attributes(message: 'Faixa de temperatura atualizada com sucesso!')
        expect_requested('/viagens/temperatura/atualizarFaixa/1', { cod_faixa_temperatura1: 2 })
      end

      it 'raises an argument error without the temperature range' do
        expect { client.update_trip_temperature_range(1, temperature_range_code: nil) }.to raise_error(ArgumentError, 'missing keywords: code')
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end

    describe '#route_templates' do
      it 'posts an empty body and returns the route templates' do
        stub_endpoint('/viagens/sm/modelos', status: true, result: [{
                        cod: 360_067_182, descricao: 'Modelo', origem: 'Av Sen Atilio Fontana, Toledo - PR', destino: 'Av Sen Atilio Fontana, Toledo - PR'
                      }])

        expect(client.route_templates).to contain_exactly(
          an_instance_of(Gerensat::RouteTemplate).and(
            have_attributes(code: 360_067_182, description: 'Modelo', origin: 'Av Sen Atilio Fontana, Toledo - PR'),
          ),
        )
        expect_requested('/viagens/sm/modelos', {})
      end
    end
  end

  describe '#create_monitoring_request' do
    let(:created) { { 'status' => true, 'result' => 'SM cadastrada com sucesso', 'id' => '5521' } }
    let(:markers) do
      [
        { name: 'Matelândia,PR', latitude: -25.2049232, longitude: -53.9505341, radius: 300 },
        { name: 'Natal,RN', latitude: -5.86603, longitude: -35.1859105, radius: 1000 },
      ]
    end
    let(:attributes) do
      { vehicle_code: 10, driver_code: 10, temperature_range_codes: [1246], cargo: { value: '300000.00', status: :loaded } }
    end
    let(:base_body) do
      { veiculo: { cod_veiculo: 10 }, motorista: { cod_motorista: 10 } }
    end
    let(:tail_body) do
      { temperatura_faixa: { cod_faixa_temperatura1: 1246 }, carga: { valor: '300000.0', cv: 'Carregado' } }
    end

    before { stub_request(:post, login_url).to_return(login_response('token-1')) }

    it 'sends a route built from a route template and returns the id of the request' do
      stub_endpoint('/viagens/sm/manual', created)

      expect(client.create_monitoring_request(**attributes, route: { template_code: 360_067_182 }))
        .to be_a(Gerensat::Result).and have_attributes(id: 5521, message: 'SM cadastrada com sucesso', warning: nil)
      expect_requested('/viagens/sm/manual', { **base_body, rota: { cod_modelo_rota: 360_067_182 }, **tail_body })
    end

    it 'sends the markers of the route with the coordinates as numbers and the radius as text' do
      stub_endpoint('/viagens/sm/manual', created)

      client.create_monitoring_request(**attributes, route: { markers: })

      expect_requested('/viagens/sm/manual', {
                         **base_body,
                         rota: {
                           marcadores: [
                             { nome: 'Matelândia,PR', lat: -25.2049232, lng: -53.9505341, raio: '300' },
                             { nome: 'Natal,RN', lat: -5.86603, lng: -35.1859105, raio: '1000' },
                           ],
                         },
                         **tail_body,
                       })
    end

    it 'sends the polyline with the time in seconds and the distance in meters' do
      stub_endpoint('/viagens/sm/manual', created)

      route = { markers:, polyline: 'a~l~Fjk~uOwHJy@P', duration_seconds: 243_720, distance_meters: 4_062_000 }
      client.create_monitoring_request(**attributes, route:)

      expect(WebMock).to have_requested(:post, "#{api_url}/viagens/sm/manual").with { |request|
        JSON.parse(request.body)['rota'].slice('polilinha', 'tempo', 'distancia') ==
          { 'polilinha' => 'a~l~Fjk~uOwHJy@P', 'tempo' => 243_720, 'distancia' => 4_062_000 }
      }.once
    end

    it 'sends the optional trailer, goods type, shipper and the three temperature sensors' do
      stub_endpoint('/viagens/sm/manual', created)

      client.create_monitoring_request(
        **attributes, route: { template_code: 7 }, trailer_plate: 'BBB1B11', goods_type: 4, temperature_range_codes: [1246, 1, 1],
                      cargo: { value: 300_000, status: :unloaded, shipper: 9 }
      )

      expect_requested('/viagens/sm/manual', {
                         veiculo: { cod_veiculo: 10 }, motorista: { cod_motorista: 10 }, carretas: { carreta1: 'BBB1B11' }, viagem: { tipo_mercadoria: 4 },
                         rota: { cod_modelo_rota: 7 },
                         temperatura_faixa: { cod_faixa_temperatura1: 1246, cod_faixa_temperatura2: 1, cod_faixa_temperatura3: 1 },
                         carga: { valor: '300000.0', cv: 'Vazio', embarcador: 9 }
                       })
    end

    it 'returns the warning the API sends about a pending issue of the request' do
      stub_endpoint('/viagens/sm/manual', created.merge('aviso' => 'Motorista sem liberação de PGR'))

      expect(client.create_monitoring_request(**attributes, route: { template_code: 7 })).to have_attributes(warning: 'Motorista sem liberação de PGR')
    end

    it 'accepts the route and the cargo as entities' do
      stub_endpoint('/viagens/sm/manual', created)

      route = Gerensat::Route.new(template_code: 7)
      cargo = Gerensat::Cargo.new(value: 10, status: :loaded)
      client.create_monitoring_request(**attributes, route:, cargo:)

      expect_requested('/viagens/sm/manual', { **base_body, rota: { cod_modelo_rota: 7 }, **tail_body, carga: { valor: '10.0', cv: 'Carregado' } })
    end

    {
      'the route has neither a template nor markers' => [{ route: {} }, 'route takes a template_code or markers'],
      'the polyline comes without the time and the distance' => [
        { route: { template_code: 7, polyline: 'abc' } }, 'missing keywords: route.duration_seconds, route.distance_meters'
      ],
      'the cargo has no value' => [{ route: { template_code: 7 }, cargo: { status: :loaded } }, 'missing keywords: cargo.value'],
      'the cargo status is unknown' => [{ route: { template_code: 7 }, cargo: { value: 1, status: :full } }, /invalid value: :full/],
      'no temperature range is given' => [{ route: { template_code: 7 }, temperature_range_codes: [] }, 'temperature_range_codes takes from 1 to 3 codes'],
      'more than three temperature ranges are given' => [
        { route: { template_code: 7 }, temperature_range_codes: [1, 2, 3, 4] }, 'temperature_range_codes takes from 1 to 3 codes'
      ],
      'the driver is missing' => [{ route: { template_code: 7 }, driver_code: nil }, 'missing keywords: driver_code'],
      'a marker has a field the API does not know' => [{ route: { markers: [{ name: 'A', city: 'B' }] } }, 'unknown keywords: city'],
      'a field the API does not know is sent' => [{ route: { template_code: 7 }, axles: 9 }, 'unknown keywords: axles'],
    }.each do |scenario, (overrides, message)|
      it "raises an argument error without calling the API when #{scenario}" do
        expect { client.create_monitoring_request(**attributes, **overrides) }.to raise_error(ArgumentError, message)
        expect(WebMock).not_to have_requested(:post, login_url)
      end
    end
  end

  describe '#inspect' do
    it 'hides the password' do
      expect(client.inspect).not_to include('secret!@')
    end
  end
end
