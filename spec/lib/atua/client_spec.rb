require 'rails_helper'

RSpec.describe Atua::Client do
  let(:base_url) { 'https://atua.example.test/adm' }
  let(:password) { 'secret-password' }
  let(:configuration) { Atua::Configuration.new(base_url:, username: 'transjr', password:) }
  let(:client) { described_class.new(configuration) }
  let(:xls) { file_fixture('atua/customers.xls').binread }
  let(:login_form) do
    <<~HTML
      <html><body><form action="login.php" method="post">
        <input type="hidden" name="f_form_login_submitted" value="1">
        <input type="hidden" name="f_origem" value="login.php">
        <input type="hidden" name="f_id_hash_aplicativo" value="">
        <input type="text" name="f_ds_apelido" value="">
        <input type="password" name="f_ds_senha" value="">
        <input type="hidden" name="f_popup" value="true">
        <input type="hidden" name="f_iframe" value="">
        <input type="submit" name="submete051031" value="Acessar">
      </form></body></html>
    HTML
  end
  let(:xls_response) { { status: 200, body: xls, headers: { 'Content-Type' => 'application/vnd.ms-excel', 'Content-Disposition' => 'attachment; filename="9430_rel.xls"' } } }
  let(:posted) { [] }

  before { allow(client).to receive(:pause) }

  def stub_login(status: 200, body: '<html>Bem-vindo</html>')
    stub_request(:get, "#{base_url}/login.php?f_popup=true")
      .to_return(status: 200, body: login_form, headers: { 'Set-Cookie' => 'PHPSESSID=abc123; path=/' })
    stub_request(:post, "#{base_url}/login.php").to_return(status:, body:)
  end

  def stub_form(endpoint, body: '<form><input type="submit" name="submete777777" value="Gerar"></form>')
    stub_request(:get, "#{base_url}/#{endpoint}").to_return(status: 200, body:)
  end

  def stub_report(endpoint, *responses)
    stub_request(:post, "#{base_url}/#{endpoint}")
      .with { |request| posted << URI.decode_www_form(request.body) }
      .to_return(*(responses.presence || [xls_response]))
  end

  def report_keys(type)
    definition = YAML.load_file(Rails.root.join("config/atua/reports/#{type}.yml"))
    [definition['submitted_field'], *definition['params'].keys]
  end

  describe '#login' do
    context 'when the credentials are accepted' do
      before { stub_login }

      it 'posts every field of the login form with the filled credentials and browser headers' do
        client.login

        expect(client).to be_logged_in
        expect(
          a_request(:post, "#{base_url}/login.php")
            .with(
              body: {
                'f_form_login_submitted' => '1',
                'f_origem' => 'login.php',
                'f_id_hash_aplicativo' => '',
                'f_ds_apelido' => 'transjr',
                'f_ds_senha' => password,
                'f_popup' => 'true',
                'f_iframe' => '',
                'submete051031' => 'Acessar',
              },
              headers: {
                'Origin' => 'https://atua.example.test',
                'Referer' => "#{base_url}/login.php?f_popup=true",
                'Cookie' => 'PHPSESSID=abc123',
                'User-Agent' => described_class::USER_AGENT,
              },
            ),
        ).to have_been_made.once
      end

      it 'fills the application hash from the configuration when present' do
        configuration = Atua::Configuration.new(base_url:, username: 'transjr', password:, device_hash: 'deadbeefhash')
        client = described_class.new(configuration)
        allow(client).to receive(:pause)

        client.login

        expect(a_request(:post, "#{base_url}/login.php").with(body: hash_including('f_id_hash_aplicativo' => 'deadbeefhash'))).to have_been_made.once
      end

      it 'sends an empty application hash when none is configured' do
        client.login

        expect(a_request(:post, "#{base_url}/login.php").with(body: hash_including('f_id_hash_aplicativo' => ''))).to have_been_made.once
      end

      it 'reads the dynamic submit button name from the login form' do
        stub_request(:get, "#{base_url}/login.php?f_popup=true")
          .to_return(status: 200, body: login_form.sub('submete051031', 'submete999999'), headers: { 'Set-Cookie' => 'PHPSESSID=abc123; path=/' })

        client.login

        expect(a_request(:post, "#{base_url}/login.php").with(body: hash_including('submete999999' => 'Acessar'))).to have_been_made.once
      end

      it 'does not log in again when the session is already open' do
        client.login
        client.login

        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end
    end

    context 'when the credentials are refused' do
      before { stub_login(body: %(<html><body><p>Senha #{password} inválida</p><input name="f_ds_senha"></body></html>)) }

      it 'raises an authentication error once, without retrying nor exposing the password' do
        expect { client.login }.to raise_error(Atua::AuthenticationError) { |error|
          expect(error.message).not_to include(password)
          expect(error.body_excerpt).to include('[FILTERED]')
          expect(error.body_excerpt).not_to include(password)
        }

        expect(client).not_to be_logged_in
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end
    end

    context 'when the login answers with a client error status' do
      before { stub_login(status: 403, body: 'Forbidden') }

      it 'raises an authentication error with the status' do
        expect { client.login }.to raise_error(Atua::AuthenticationError) { |error| expect(error.status).to eq(403) }
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end
    end

    context 'when the login post answers with a server error' do
      before { stub_login(status: 520, body: 'Web server is returning an unknown error') }

      it 'raises a session error without repeating the login' do
        expect { client.login }.to raise_error(Atua::SessionError, /HTTP 520/) { |error| expect(error.status).to eq(520) }
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end
    end
  end

  describe '#download' do
    context 'with a report that has a form button' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php')
        stub_report('rel_cliente_detalhado.php')
      end

      it 'returns the raw content, content type and suggested file name' do
        downloads = client.download(:customers)

        expect(downloads.size).to eq(1)
        expect(downloads.first.content).to eq(xls)
        expect(downloads.first.content_type).to eq('application/vnd.ms-excel')
        expect(downloads.first.filename).to eq('9430_rel.xls')
        expect(downloads.first.report_type).to eq(:customers)
      end

      it 'submits the button name read from the form' do
        client.download(:customers)

        expect(posted.first.last).to eq(%w[submete777777 Gerar])
        expect(posted.first.map(&:first)).not_to include('submete101053')
      end

      it 'sends the session cookie, origin and referer to the report' do
        client.download(:customers)

        expect(
          a_request(:post, "#{base_url}/rel_cliente_detalhado.php")
            .with(headers: { 'Cookie' => 'PHPSESSID=abc123', 'Origin' => 'https://atua.example.test', 'Referer' => "#{base_url}/rel_cliente_detalhado.php" }),
        ).to have_been_made.once
      end

      it 'waits 2 seconds between requests' do
        client.download(:customers)

        expect(client).to have_received(:pause).with(2).exactly(3).times
      end

      it 'reuses the session for the next reports' do
        client.download(:customers)
        client.download(:customers)

        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end

      it 'calls the block with each download' do
        yielded = []
        client.download(:customers) { |download| yielded << download.report_type }

        expect(yielded).to eq([:customers])
      end
    end

    context 'when the form does not show the submit button' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php', body: '<form></form>')
        stub_report('rel_cliente_detalhado.php')
      end

      it 'falls back to the button name of the configuration' do
        client.download(:customers)

        expect(posted.first.last).to eq(%w[submete101053 Gerar])
      end
    end

    context 'when building the parameters of each report' do
      before do
        travel_to Time.zone.local(2026, 10, 13, 9, 0)
        stub_login
        %w[rel_manifesto_detalhado.php rel_caixa_detalhado.php rel_cliente_detalhado.php rel_veiculo_terceiro_detalhado.php].each { stub_form(it) }
        %w[rel_ctrc_detalhado.php rel_manifesto_detalhado.php rel_caixa_detalhado.php rel_cliente_detalhado.php rel_veiculo_terceiro_detalhado.php].each { stub_report(it) }
      end

      it 'posts transport documents straight to the report with the issue dates' do
        client.download(:transport_documents, start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 13))
        params = posted.first.to_h

        expect(a_request(:get, "#{base_url}/rel_ctrc_detalhado.php")).not_to have_been_made
        expect(posted.first.map(&:first)).to eq(report_keys(:transport_documents))
        expect(params).to include(
          'f__submitted' => '1',
          'f_dt_emissao_inicio' => '01/10/2026',
          'f_dt_emissao_final' => '13/10/2026',
          'f_cd_pessoa_matriz_0' => '2',
          'f_id_cancelado_sistema' => '0',
          'f_id_formato' => '2',
          'f_id_permite_submit' => '1',
          'f_arr_nm_campos_dinamicos[cd_ctrc]' => '1',
          'f_dt_lancamento_inicio' => '',
        )
        expect(params.keys.grep(/\Asubmete/)).to be_empty
      end

      it 'defaults the period to the current day when no dates are given' do
        client.download(:transport_documents)
        params = posted.first.to_h

        expect(params).to include('f_dt_emissao_inicio' => '13/10/2026', 'f_dt_emissao_final' => '13/10/2026')
      end

      it 'defaults the start date to the end date when just the end date is given' do
        client.download(:manifests, end_date: Date.new(2026, 10, 10))
        params = posted.first.to_h

        expect(params).to include('f_dt_lancamento_inicio' => '10/10/2026', 'f_dt_lancamento_termino' => '10/10/2026')
      end

      it 'posts manifests with the posting dates and the button' do
        client.download(:manifests, start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 13))
        params = posted.first.to_h

        expect(posted.first.map(&:first)).to eq([*report_keys(:manifests), 'submete777777'])
        expect(params).to include(
          'f__submitted' => '1',
          'f_dt_lancamento_inicio' => '01/10/2026',
          'f_dt_lancamento_termino' => '13/10/2026',
          'f_cd_pessoa_matriz' => '2',
          'f_id_situacao' => '4',
          'f_dt_emissao_inicio' => '',
          'submete777777' => 'Gerar',
        )
      end

      it 'posts expenses with the posting dates and today as the billing base date' do
        client.download(:expenses, start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 13))
        params = posted.first.to_h

        expect(posted.first.map(&:first)).to eq([*report_keys(:expenses), 'submete777777'])
        expect(params).to include(
          'f__submitted' => '1',
          'f_dt_lancamento_inicial' => '01/10/2026',
          'f_dt_lancamento_final' => '13/10/2026',
          'f_dt_base_id_cobranca' => '13/10/2026',
          'f_cd_pessoa_matriz' => '',
          'f_id_tipo_estoque' => '{0}',
          'f_id_listar' => 'Despesa',
          'f_id_ordenacao' => '2',
        )
      end

      it 'posts customers without period' do
        client.download(:customers)
        params = posted.first.to_h

        expect(posted.first.map(&:first)).to eq([*report_keys(:customers), 'submete777777'])
        expect(params).to include('f__submitted' => '1', 'f_dt_emissao_inicio' => '', 'f_dt_emissao_termino' => '', 'f_id_atividade' => '~*', 'f_id_tipo_cliente' => '0')
      end

      it 'posts vehicles with its own control field' do
        client.download(:vehicles)
        params = posted.first.to_h

        expect(posted.first.map(&:first)).to eq([*report_keys(:vehicles), 'submete777777'])
        expect(params).to include('f_form_submitted' => '1', 'f_id_situacao_cadastro' => '2', 'f_id_lista_motorista' => '1')
        expect(params).not_to have_key('f__submitted')
      end
    end

    context 'with invalid periods' do
      it 'refuses dates on reports without period' do
        expect { client.download(:vehicles, start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 2)) }.to raise_error(ArgumentError)
      end

      it 'refuses a start date after the end date' do
        expect { client.download(:manifests, start_date: Date.new(2026, 10, 2), end_date: Date.new(2026, 10, 1)) }.to raise_error(ArgumentError)
      end

      it 'refuses an unknown report' do
        expect { client.download(:invoices) }.to raise_error(ArgumentError)
      end
    end

    context 'when the period is longer than 31 days' do
      before do
        stub_login
        stub_report('rel_ctrc_detalhado.php')
      end

      it 'splits the period in monthly slices' do
        downloads = client.download(:transport_documents, start_date: Date.new(2026, 8, 15), end_date: Date.new(2026, 10, 2))

        expect(downloads.map { [it.start_date, it.end_date] }).to eq(
          [
            [Date.new(2026, 8, 15), Date.new(2026, 8, 31)],
            [Date.new(2026, 9, 1), Date.new(2026, 9, 30)],
            [Date.new(2026, 10, 1), Date.new(2026, 10, 2)],
          ],
        )
        expect(posted.map { it.to_h.values_at('f_dt_emissao_inicio', 'f_dt_emissao_final') }).to eq(
          [%w[15/08/2026 31/08/2026], %w[01/09/2026 30/09/2026], %w[01/10/2026 02/10/2026]],
        )
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end

      it 'keeps a period of exactly 31 days in a single request' do
        client.download(:transport_documents, start_date: Date.new(2026, 8, 15), end_date: Date.new(2026, 9, 14))

        expect(posted.size).to eq(1)
      end
    end

    context 'when the session expires' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php')
      end

      it 'logs in again once and repeats the download' do
        stub_report('rel_cliente_detalhado.php', { status: 200, body: login_form }, xls_response)

        downloads = client.download(:customers)

        expect(downloads.first.content).to eq(xls)
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.twice
        expect(posted.size).to eq(2)
      end

      it 'raises a session error when it expires again after the new login' do
        stub_report('rel_cliente_detalhado.php', { status: 200, body: login_form })

        expect { client.download(:customers) }.to raise_error(Atua::SessionError)
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.twice
      end
    end

    context 'when the server answers 520' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php')
      end

      it 'retries with increasing waits and returns the file' do
        stub_report('rel_cliente_detalhado.php', { status: 520, body: 'Cloudflare 520' }, { status: 520, body: 'Cloudflare 520' }, xls_response)

        downloads = client.download(:customers)

        expect(downloads.first.content).to eq(xls)
        expect(posted.size).to eq(3)
        expect(client).to have_received(:pause).with(5).ordered
        expect(client).to have_received(:pause).with(10).ordered
      end

      it 'gives up after 3 attempts' do
        stub_report('rel_cliente_detalhado.php', { status: 520, body: 'Cloudflare 520' })

        expect { client.download(:customers) }.to raise_error(Atua::DownloadError, /HTTP 520/) { |error| expect(error.status).to eq(520) }
        expect(posted.size).to eq(3)
      end

      it 'does not retry when the retries are disabled' do
        client = described_class.new(configuration, retries: false)
        allow(client).to receive(:pause)
        stub_report('rel_cliente_detalhado.php', { status: 520, body: 'Cloudflare 520' })

        expect { client.download(:customers) }.to raise_error(Atua::DownloadError, /HTTP 520/)
        expect(posted.size).to eq(1)
      end
    end

    context 'when the request times out' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php')
        stub_request(:post, "#{base_url}/rel_cliente_detalhado.php").to_timeout.then.to_return(xls_response)
      end

      it 'retries the request' do
        expect(client.download(:customers).first.content).to eq(xls)
        expect(a_request(:post, "#{base_url}/rel_cliente_detalhado.php")).to have_been_made.twice
      end
    end

    context 'when the report comes as HTML instead of Excel' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php')
        stub_report('rel_cliente_detalhado.php', { status: 200, body: '<html><body>Nenhum registro encontrado</body></html>', headers: { 'Content-Type' => 'text/html' } })
      end

      it 'raises a download error with an excerpt of the body without retrying' do
        expect { client.download(:customers) }.to raise_error(Atua::DownloadError, /Nenhum registro encontrado/) { |error|
          expect(error.status).to eq(200)
          expect(error.headers).to eq('content-type' => 'text/html')
          expect(error.body_excerpt).to eq('<html><body>Nenhum registro encontrado</body></html>')
        }
        expect(posted.size).to eq(1)
      end
    end

    context 'when no record matches the filters' do
      let(:no_records) do
        body = '<html><head><meta charset="UTF-8"></head><body><h4>Não há registros para o(s) filtro(s) informado(s)!</h4></body></html>'
        { status: 200, body:, headers: { 'Content-Type' => 'text/html; charset=UTF-8' } }
      end
      let(:date) { Date.new(2026, 12, 28) }

      before { stub_login }

      it 'returns an empty download for a report with a period' do
        stub_report('rel_ctrc_detalhado.php', no_records)

        download = client.download(:transport_documents, start_date: date, end_date: date).sole

        expect(download).to be_empty
        expect(download).to have_attributes(start_date: date, end_date: date, size: 0)
        expect(posted.size).to eq(1)
      end

      context 'with a stored session' do
        let!(:tenant) { create(:tenant) }
        let!(:session) { create(:atua_session, tenant:, base_url:, username: 'transjr') }
        let(:client) { described_class.new(configuration, tenant:) }

        it 'keeps the session instead of logging in again' do
          stub_report('rel_ctrc_detalhado.php', no_records)

          expect(client.download(:transport_documents, start_date: date, end_date: date).sole).to be_empty
          expect(a_request(:post, "#{base_url}/login.php")).not_to have_been_made
          expect(posted.size).to eq(1)
          expect(Atua::Session.sole).to eq(session)
        end
      end

      it 'still fails for a registry, which is never empty' do
        stub_form('rel_cliente_detalhado.php')
        stub_report('rel_cliente_detalhado.php', no_records)

        expect { client.download(:customers) }.to raise_error(Atua::DownloadError, /Não há registros/)
      end
    end

    context 'when the response has no file name' do
      before do
        stub_login
        stub_report('rel_ctrc_detalhado.php', { status: 200, body: xls })
      end

      it 'suggests a name with the report and the period' do
        download = client.download(:transport_documents, start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 1)).first

        expect(download.filename).to eq('transport_documents_20261001.xls')
      end
    end
  end

  describe 'device cookie' do
    let(:device_cookie) { 'c_ds_dispositivo_transjr_9430=token123' }
    let(:configuration) { Atua::Configuration.new(base_url:, username: 'transjr', password:, device_cookie:) }

    before { stub_login }

    it 'sends the seeded device cookie from the first request' do
      client.login

      expect(a_request(:get, "#{base_url}/login.php?f_popup=true").with(headers: { 'Cookie' => device_cookie })).to have_been_made.once
    end

    it 'keeps the device cookie available alongside the session cookie' do
      client.login

      expect(client.device_cookie).to eq(device_cookie)
    end

    it 'updates the device cookie when the server sends a new one' do
      stub_request(:get, "#{base_url}/login.php?f_popup=true")
        .to_return(status: 200, body: login_form, headers: { 'Set-Cookie' => ['PHPSESSID=abc123; path=/', 'c_ds_dispositivo_transjr_9430=renewed; path=/'] })

      client.login

      expect(client.device_cookie).to eq('c_ds_dispositivo_transjr_9430=renewed')
    end

    context 'with the application hash configured' do
      let(:configuration) { Atua::Configuration.new(base_url:, username: 'transjr', password:, device_cookie:, device_hash: 'deadbeefhash') }

      it 'sends the application hash and the device cookie in every request' do
        client.login

        cookie = "id_hash_aplicativo=deadbeefhash; #{device_cookie}"
        expect(a_request(:get, "#{base_url}/login.php?f_popup=true").with(headers: { 'Cookie' => cookie })).to have_been_made.once
        expect(a_request(:post, "#{base_url}/login.php").with(headers: { 'Cookie' => "#{cookie}; PHPSESSID=abc123" })).to have_been_made.once
      end

      it 'keeps sending them after the session expires and the client logs in again' do
        stub_form('rel_cliente_detalhado.php')
        stub_report('rel_cliente_detalhado.php', { status: 200, body: login_form }, xls_response)

        client.download(:customers)

        expect(
          a_request(:get, "#{base_url}/login.php?f_popup=true").with(headers: { 'Cookie' => "id_hash_aplicativo=deadbeefhash; #{device_cookie}" }),
        ).to have_been_made.twice
      end
    end

    context 'without a seeded device cookie' do
      let(:configuration) { Atua::Configuration.new(base_url:, username: 'transjr', password:) }

      it 'has no device cookie' do
        client.login

        expect(client.device_cookie).to be_nil
      end
    end
  end

  describe 'device verification' do
    let(:base_url) { 'http://localhost:4567/adm' }

    around { |example| ClimateControl.modify(ATUA_MOCK_DEVICE_VERIFICATION: 'true', ATUA_MOCK_DEVICE_CODE: 'XYZ789') { example.run } }

    before do
      require Rails.root.join('mock/atua_server')
      AtuaServer.set(:trusted_devices, Set.new)
      AtuaServer.set(:pending_codes, {})
      AtuaServer.set(:verified_sessions, {})
      stub_request(:any, /localhost:4567/).to_rack(AtuaServer)
    end

    it 'raises a device verification error when the Atua asks for the e-mail code' do
      expect { client.login }.to raise_error(Atua::DeviceVerificationError, /não reconheceu o dispositivo/)
      expect(client).not_to be_logged_in
    end

    it 'asks the Atua to send the code and returns the session to confirm it' do
      state = client.request_device_code

      expect(state).to include('person_id' => '9430', 'masked_email' => 'int*******@t******.test')
      expect(state['cookies']).to include('PHPSESSID')
      expect(state['form_fields']).to include('f_origem' => 'index.php', 'f_id_hash_aplicativo' => '')
      expect(state['form_fields']).not_to have_key('f_ds_senha')
      expect(
        a_request(:get, "#{base_url}/lib/jaguar/AjaxIframe.php")
          .with(query: { 'c' => 'UsuarioAutenticacao', 'a' => 'enviarCodigoValidacao',
                         'p' => { 'cdPessoa' => '9430', 'idTipoModal' => '2', 'dsDadoAutenticacao' => 'integracao@transjr.test' } },
                headers: { 'X-Requested-With' => 'XMLHttpRequest' }),
      ).to have_been_made.once
    end

    it 'confirms the code in a new client and logs in with the device returned by the Atua' do
      state = JSON.parse(client.request_device_code.to_json)

      other_client = described_class.new(configuration)
      allow(other_client).to receive(:pause)
      device = other_client.confirm_device(state, ' xyz789 ')

      expect(other_client).to be_logged_in
      expect(device.device_hash).to match(/\A\h{64}\z/)
      expect(device.device_cookie).to eq("c_ds_dispositivo_mock_9430=#{device.device_hash}")

      trusted = described_class.new(Atua::Configuration.new(base_url:, username: 'transjr', password:, device_hash: device.device_hash,
                                                            device_cookie: device.device_cookie))
      allow(trusted).to receive(:pause)
      trusted.login

      expect(trusted).to be_logged_in
    end

    it 'raises the message of the Atua when the code is wrong' do
      state = client.request_device_code

      expect { described_class.new(configuration).tap { |c| allow(c).to receive(:pause) }.confirm_device(state, 'WRONG1') }
        .to raise_error(Atua::DeviceVerificationError, 'Código inválido.')
    end

    it 'returns nothing when the device is already trusted' do
      ClimateControl.modify(ATUA_MOCK_DEVICE_VERIFICATION: 'false') do
        expect(client.request_device_code).to be_nil
        expect(a_request(:get, /AjaxIframe\.php/)).not_to have_been_made
      end
    end
  end

  describe 'stored session' do
    let!(:tenant) { create(:tenant) }
    let(:client) { described_class.new(configuration, tenant:) }
    let(:html) { { status: 200, body: '<script>top.location = "login.php"</script>', headers: { 'Content-Type' => 'text/html' } } }

    before do
      stub_login
      stub_form('rel_cliente_detalhado.php')
    end

    it 'reuses the session in the next client without logging in again' do
      stub_report('rel_cliente_detalhado.php')
      client.download(:customers)

      other_client = described_class.new(configuration, tenant:)
      allow(other_client).to receive(:pause)
      other_client.download(:customers)

      expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      expect(a_request(:post, "#{base_url}/rel_cliente_detalhado.php").with(headers: { 'Cookie' => 'PHPSESSID=abc123' })).to have_been_made.twice
      expect(other_client).to be_logged_in
    end

    it 'does not use the session of another tenant' do
      create(:atua_session, base_url:, username: 'transjr')

      client.login

      expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
    end

    context 'with an expired session' do
      before { create(:atua_session, tenant:, base_url:, username: 'transjr') }

      it 'logs in again and replaces it when the login form comes back' do
        stub_report('rel_cliente_detalhado.php', { status: 200, body: login_form }, xls_response)

        expect(client.download(:customers).first.content).to eq(xls)
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
        expect(Atua::Session.cookies_for(tenant, configuration)).to eq('PHPSESSID' => 'abc123')
      end

      it 'logs in again when any other page comes instead of the report' do
        stub_report('rel_cliente_detalhado.php', html, xls_response)

        expect(client.download(:customers).first.content).to eq(xls)
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end

      it 'reports the unexpected page when it comes back after the new login' do
        stub_report('rel_cliente_detalhado.php', html)

        expect { client.download(:customers) }.to raise_error(Atua::DownloadError)
        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end

      it 'removes it when the new login is refused' do
        stub_login(body: login_form)
        stub_report('rel_cliente_detalhado.php', { status: 200, body: login_form })

        expect { client.download(:customers) }.to raise_error(Atua::AuthenticationError)
        expect(Atua::Session.count).to eq(0)
      end

      it 'ignores it when the device registration asks for a code' do
        client.request_device_code

        expect(a_request(:post, "#{base_url}/login.php")).to have_been_made.once
      end
    end

    it 'stores the cookies the Atua renews during a download' do
      stub_report('rel_cliente_detalhado.php', xls_response.deep_merge(headers: { 'Set-Cookie' => 'PHPSESSID=renewed; path=/' }))

      client.download(:customers)

      expect(Atua::Session.cookies_for(tenant, configuration)).to eq('PHPSESSID' => 'renewed')
    end
  end

  describe 'request history' do
    context 'with a report download' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php')
        stub_report('rel_cliente_detalhado.php')
      end

      it 'records every request with the password filtered and the spreadsheet kept out of the body' do
        expect { client.download(:customers) }.to change(Admin::HttpRequest, :count).by(4)

        requests = Admin::HttpRequest.order(:id)
        expect(requests.map { |request| [request.integration_type, request.http_method, request.url, request.status_code] }).to eq(
          [
            ['atua', 'GET', "#{base_url}/login.php?f_popup=true", 200],
            ['atua', 'POST', "#{base_url}/login.php", 200],
            ['atua', 'GET', "#{base_url}/rel_cliente_detalhado.php", 200],
            ['atua', 'POST', "#{base_url}/rel_cliente_detalhado.php", 200],
          ],
        )
        expect(requests.second.request_body).to include('f_ds_apelido=transjr', 'f_ds_senha=[FILTERED]')
        expect(requests.second.request_body).not_to include(password)
        expect(requests.second.request_headers['cookie']).to eq('PHPSESSID=[FILTERED]')
        expect(requests.first.response_headers['set-cookie']).to eq('PHPSESSID=[FILTERED]; path=/')
        expect(requests.last).to have_attributes(response_binary: true, response_body: nil, response_size: xls.bytesize)
      end
    end

    context 'when a request is retried' do
      before do
        stub_login
        stub_form('rel_cliente_detalhado.php')
        stub_report('rel_cliente_detalhado.php', { status: 520, body: 'Cloudflare 520' }, xls_response)
      end

      it 'records each attempt' do
        client.download(:customers)

        report_requests = Admin::HttpRequest.where(http_method: 'POST', url: "#{base_url}/rel_cliente_detalhado.php").order(:id)
        expect(report_requests.map { |request| [request.attempt, request.status_code, request.response_body] }).to eq([[1, 520, 'Cloudflare 520'], [2, 200, nil]])
      end
    end

    context 'when the login redirects to the home page' do
      before do
        stub_request(:get, "#{base_url}/login.php?f_popup=true").to_return(status: 200, body: login_form)
        stub_request(:post, "#{base_url}/login.php").to_return(status: 302, headers: { 'Location' => 'index.php' })
        stub_request(:get, "#{base_url}/index.php").to_return(status: 200, body: '<html>Bem-vindo</html>')
      end

      it 'records the redirect hops under the same trace' do
        client.login

        post, redirected = Admin::HttpRequest.order(:id).last(2)
        expect([post.status_code, redirected.status_code, redirected.url]).to eq([302, 200, "#{base_url}/index.php"])
        expect(redirected.trace_id).to eq(post.trace_id)
        expect(redirected.chain).to eq([post, redirected])
      end
    end
  end

  describe '#inspect' do
    it 'does not show the password' do
      expect(client.inspect).not_to include(password)
    end
  end
end
