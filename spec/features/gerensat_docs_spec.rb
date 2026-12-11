require 'rails_helper'

describe 'Gerensat API documentation' do
  let!(:tenant) { create(:tenant) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:gerensat_docs_resource) { create(:resource, slug: 'gerensat_docs', name: 'Documentação Gerensat', writable: false) }

  def sidebar_items
    within('#sidebar') { all('.nav-link').map { |link| link.text.squish } }
  end

  context 'when a user with the resource is signed in on the app host', :app do
    let!(:user) { create(:user, tenant:) }

    before do
      create(:access, user:, resource: app_resource)
      create(:access, user:, resource: gerensat_docs_resource)
      login_as(user, scope: :user)
    end

    scenario 'opens the documentation from the integrations menu' do
      visit root_path

      expect(sidebar_items).to include('Integrações', 'Gerensat (API)')

      within('#sidebar') { click_on 'Gerensat (API)' }

      expect(page).to have_current_path(gerensat_docs_path)
      expect(page).to have_css('h1.page-title', text: 'Documentação da API Gerensat')
    end

    scenario 'shows the base URL, the authentication and the response format' do
      visit gerensat_docs_path

      expect(page).to have_text('https://gerensat.dev.br/Api')
      expect(page).to have_text('Faça login em /usuario/login com o usuário e a senha da integração')
      expect(page).to have_text('Authorization: Bearer <token>')
      expect(page).to have_text('Toda resposta traz status (true quando a chamada deu certo), result (os dados ou a mensagem) e id.')

      within('#gerensat-endpoint-login') do
        expect(page).to have_text('POST /usuario/login')
        expect(html_table_to_rows).to eq(
          [%w[Nome Local Tipo Obrigatoriedade], %w[usuario Corpo Texto Obrigatório], %w[senha Corpo Texto Obrigatório]],
        )
      end
    end

    scenario 'lists the endpoint groups with their counts' do
      visit gerensat_docs_path

      groups = all('#gerensat-groups > .accordion-item > .accordion-header').map { |header| header.text.squish }

      expect(groups).to eq(
        [
          'Veículos 5 endpoints', 'Motoristas 4 endpoints', 'Marcas 4 endpoints', 'Modelos 5 endpoints',
          'Faixas de temperatura 5 endpoints', 'Eventos 2 endpoints', 'Viagens e SM 6 endpoints', 'Posições 3 endpoints'
        ],
      )
      expect(page).to have_css('#gerensat-groups .gerensat-endpoint-button', count: 34)
    end

    scenario 'shows the path, description, parameters and examples of an endpoint' do
      visit gerensat_docs_path

      within('#gerensat-endpoint-position-history') do
        expect(page).to have_text('POST /posicoes/historico')
        expect(page).to have_text('Lista o histórico de posições de um veículo entre duas datas.')
        expect(html_table_to_rows).to eq(
          [
            %w[Nome Local Tipo Obrigatoriedade],
            %w[cod_veiculo Corpo Inteiro Obrigatório],
            ['di', 'Corpo', 'Data (AAAA-MM-DD)', 'Obrigatório'],
            ['df', 'Corpo', 'Data (AAAA-MM-DD)', 'Obrigatório'],
          ],
        )
        expect(page).to have_text('"cod_veiculo": 1520')
        expect(page).to have_text('"distancia": 1200')
      end

      within('#gerensat-endpoint-vehicles') do
        expect(page).to have_text('Sem parâmetros.')
      end
    end

    scenario 'opens an endpoint on a phone screen without scrolling the page sideways', :js do
      use_mobile_screen(width: 360)

      visit gerensat_docs_path

      click_on 'Posições'
      expect(page).to have_css('#gerensat-group-positions.collapse.show')

      find('#gerensat-endpoint-position-history .accordion-button').click
      expect(page).to have_css('#gerensat-endpoint-position-history-body.collapse.show')

      within('#gerensat-endpoint-position-history-body') do
        expect(page).to have_text('Exemplo de resposta')
        expect(page).to have_css('pre.gerensat-json', text: '"distancia": 1200')
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when a user with the resource executes an endpoint', :app do
    let!(:user) { create(:user, tenant:) }
    let(:api_url) { 'https://gerensat.example.test/Api' }

    before do
      create(:access, user:, resource: app_resource)
      create(:access, user:, resource: gerensat_docs_resource)
      allow(Gerensat).to receive_messages(username: 'api.test', password: 'secret!@', url: api_url)
      stub_request(:post, "#{api_url}/usuario/login")
        .to_return(status: 200, body: { status: true, result: { token: 'token-1', expires: '7h' }, id: 1 }.to_json)
      login_as(user, scope: :user)
    end

    def stub_gerensat(path, payload, status: 200)
      stub_request(:post, "#{api_url}#{path}").to_return(status:, body: payload.to_json)
    end

    def open_endpoint(group, key)
      click_on group
      expect(page).to have_css("#gerensat-group-#{Gerensat::Endpoint.find(key).group.to_s.dasherize}.collapse.show")

      endpoint = Gerensat::Endpoint.find(key)
      find("##{endpoint.dom_id} .accordion-button").click
      expect(page).to have_css("##{endpoint.dom_id}-body.collapse.show")
    end

    def execute(key, values = {})
      page.driver.submit :post, execute_gerensat_docs_path(endpoint: key), { values: }
    end

    scenario 'runs a query endpoint and shows the JSON returned by the API in a modal', :js do
      stub_gerensat('/veiculo/obter/1520', { status: true, result: { cod_veiculo: 1520, placa: 'ABC1D23', status: 'Ativo' }, id: 1 })

      visit gerensat_docs_path
      open_endpoint('Veículos', :vehicle)

      within('#gerensat-endpoint-vehicle-body') do
        fill_in 'cod_veiculo', with: '1520'
        click_on 'Executar'
      end

      within_modal('#gerensat_response_modal') do
        expect(page).to have_text('Resposta de /veiculo/obter')
        expect(page).to have_text('A API respondeu com sucesso.')
        expect(page).to have_css('pre.gerensat-json', text: '"placa": "ABC1D23"')
      end
      expect(WebMock).to have_requested(:post, "#{api_url}/veiculo/obter/1520").once
      expect(page).to have_current_path(gerensat_docs_path)
    end

    scenario 'sends the trip flag checked on the form', :js do
      stub_gerensat('/posicoes/ultimas', { status: true, result: [{ cod_veiculo: 1520, placa: 'ABC1D23' }], id: 1 })

      visit gerensat_docs_path
      open_endpoint('Posições', :last_positions)

      within('#gerensat-endpoint-last-positions-body') do
        check 'statusViagem: Sim (true)'
        expect(page).to have_checked_field('statusViagem: Sim (true)')
        click_on 'Executar'
      end

      within_modal('#gerensat_response_modal') do
        expect(page).to have_css('pre.gerensat-json', text: '"cod_veiculo": 1520')
      end
      expect(WebMock).to have_requested(:post, "#{api_url}/posicoes/ultimas").with(body: { statusViagem: true }.to_json).once
    end

    scenario 'runs an endpoint on a phone screen', :js do
      use_mobile_screen(width: 360)
      stub_gerensat('/marca/listar', { status: true, result: [{ cod_marca: 3, nome: 'Scania' }], id: 1 })

      visit gerensat_docs_path
      open_endpoint('Marcas', :brands)
      within('#gerensat-endpoint-brands-body') { click_on 'Executar' }

      within_modal('#gerensat_response_modal') do
        expect(page).to have_css('pre.gerensat-json', text: '"nome": "Scania"')
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'records the execution in the HTTP requests of the admin' do
      stub_gerensat('/veiculo/listar', { status: true, result: [], id: 1 })

      expect { execute(:vehicles) }.to change { Admin::HttpRequest.where(integration_type: 'gerensat').count }.by(2)

      expect(page.status_code).to eq(200)
      expect(page.body).to include('turbo-stream action="update" target="remote-container"')
    end

    scenario 'shows the error returned by the API' do
      stub_gerensat('/viagens/obter/77', { status: false, result: 'Viagem não encontrada', id: -1 })

      execute(:trip, cod_viagem: '77')

      expect(page.status_code).to eq(422)
      expect(page.body).to include('A chamada não foi executada.')
      expect(page.body).to include('Viagem não encontrada')
    end

    scenario 'shows the validation errors without calling the API' do
      execute(:position_history, cod_veiculo: 'abc', di: '2026-12-10', df: '2026-12-01')

      expect(page.status_code).to eq(422)
      expect(page.body).to include('O parâmetro cod_veiculo deve ser um número inteiro.')
      expect(page.body).to include('A data inicial (di) não pode ser depois da data final (df).')
      expect(WebMock).not_to have_requested(:post, /gerensat\.example\.test/)
    end

    scenario 'does not show the execute button on a write endpoint' do
      visit gerensat_docs_path

      within('#gerensat-endpoint-create-vehicle') do
        expect(page).to have_text('Endpoint de escrita: não pode ser executado pela documentação')
        expect(page).to have_no_button('Executar')
      end
      within('#gerensat-endpoint-login') do
        expect(page).to have_no_button('Executar')
        expect(page).to have_no_text('Endpoint de escrita')
      end
      within('#gerensat-endpoint-vehicles') { expect(page).to have_button('Executar') }
      expect(page).to have_button('Executar', count: 22)
    end

    scenario 'refuses a direct request to a write endpoint or to the login' do
      execute(:create_vehicle, placa: 'ABC1D23')
      expect(page.status_code).to eq(404)

      execute(:login)
      expect(page.status_code).to eq(404)

      execute(:unknown)
      expect(page.status_code).to eq(404)

      expect(WebMock).not_to have_requested(:post, /gerensat\.example\.test/)
    end
  end

  context 'when the user does not have the resource', :app do
    let!(:user) { create(:user, tenant:) }

    before do
      create(:access, user:, resource: app_resource)
      login_as(user, scope: :user)
    end

    scenario 'does not see the menu item' do
      visit root_path

      expect(sidebar_items).not_to include('Integrações', 'Gerensat (API)')
    end

    scenario 'is not allowed to execute an endpoint' do
      page.driver.submit :post, execute_gerensat_docs_path(endpoint: :vehicles), {}

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(WebMock).not_to have_requested(:post, /gerensat/)
    end

    scenario 'is not allowed to open the documentation' do
      visit gerensat_docs_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_css('h1.page-title', text: 'Documentação da API Gerensat')
    end
  end

  context 'when the user opens it on the logistics host' do
    let!(:user) { create(:user, tenant:) }

    before do
      create(:access, user:, resource: gerensat_docs_resource)
      login_as(user, scope: :user)
    end

    scenario 'answers not found' do
      visit gerensat_docs_path

      expect(page.status_code).to eq(404)
    end

    scenario 'does not see the menu item' do
      visit root_path

      expect(sidebar_items).not_to include('Integrações', 'Gerensat (API)')
    end
  end
end
