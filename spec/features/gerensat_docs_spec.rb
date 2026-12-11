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
