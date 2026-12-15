require 'rails_helper'

describe 'User documentation pages', :docs do
  let!(:tenant) { create(:tenant) }

  before do
    use_docs_files(
      '01-inicio.md' => "# Como usar a documentação\n\nBem-vindo à **documentação**.\n\n| Tela | Para que serve |\n| --- | --- |\n| Fretes | Acompanhar o faturamento |\n",
      '02-fretes/index.md' => "# Fretes\n\nVisão geral dos fretes.\n",
      '02-fretes/01-ranking.md' => "# Ranking de fretes\n\nComo ler o ranking.\n\n<script>alert('x')</script>\n",
    )
  end

  def back_to_system_host
    URI.parse(within('#sidebar') { find_link('Voltar ao sistema')[:href] }).host
  end

  def sidebar_items
    within('#sidebar') { all('.nav-link').map { |link| link.text.squish } }
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen of the docs subdomain' do
      visit docs_root_path

      expect(page).to have_current_path(new_user_session_path)
      expect(URI.parse(page.current_url).host).to eq(Rails.application.config.x.docs_host)
    end
  end

  context 'when a user signs in through the docs login screen' do
    let!(:user) { create(:user, tenant:) }

    scenario 'lands on the documentation home' do
      visit new_user_session_path
      fill_in 'E-mail', with: user.email
      fill_in 'Senha', with: 'Senha123!'
      click_on 'Entrar'

      expect(page).to have_current_path('/')
      expect(page).to have_css('.page-header h1.page-title', text: 'Como usar a documentação')
    end

    scenario 'links back to the module the user came from before signing in' do
      visit docs_root_path(from: 'manutencao')
      fill_in 'E-mail', with: user.email
      fill_in 'Senha', with: 'Senha123!'
      click_on 'Entrar'

      expect(page).to have_current_path('/')
      expect(back_to_system_host).to eq(Rails.application.config.x.maintenance_host)
    end
  end

  context 'with a signed in operator without any resource' do
    let!(:user) { create(:user, tenant:, user_type: :operator) }

    before { login_as(user, scope: :user) }

    scenario 'reads the home page with the pages in the sidebar' do
      visit docs_root_path

      expect(page).to have_css('.page-header h1.page-title', text: 'Como usar a documentação')
      expect(page).to have_css('.docs-content strong', text: 'documentação')
      expect(html_table_to_rows(table: find('.docs-content table'))).to eq([['Tela', 'Para que serve'], ['Fretes', 'Acompanhar o faturamento']])
      expect(sidebar_items).to eq(['Como usar a documentação', 'Fretes', 'Fretes', 'Ranking de fretes', 'Novidades', 'Voltar ao sistema'])
      expect(page).to have_no_link('Documentação')
    end

    scenario 'opens a page of a section from the sidebar' do
      visit docs_root_path
      within('#sidebar') { click_on 'Ranking de fretes' }

      expect(page).to have_current_path('/fretes/ranking')
      expect(page).to have_css('.page-header h1.page-title', text: 'Ranking de fretes')
      expect(page).to have_css('#sidebar .sidebar-sublink.active', text: 'Ranking de fretes')
      expect(page).to have_text("<script>alert('x')</script>")
      expect(page).to have_no_css('.docs-content script', visible: :all)
    end

    scenario 'links back to the logistics system when the origin is unknown' do
      visit docs_root_path

      expect(back_to_system_host).to eq(Rails.application.config.x.logistics_host)
    end

    scenario 'links back to the module the user came from on every page' do
      visit docs_root_path(from: 'rh')

      expect(back_to_system_host).to eq(Rails.application.config.x.hr_host)

      within('#sidebar') { click_on 'Ranking de fretes' }

      expect(back_to_system_host).to eq(Rails.application.config.x.hr_host)
    end

    scenario 'keeps the last module the user came from' do
      visit docs_root_path(from: 'manutencao')
      visit docs_root_path(from: 'app')

      expect(back_to_system_host).to eq(Rails.application.config.x.app_host)
    end

    scenario 'ignores an origin that is not a module of the system' do
      visit docs_root_path(from: 'manutencao')
      visit docs_root_path(from: 'admin')
      visit docs_root_path(from: 'docs')

      expect(back_to_system_host).to eq(Rails.application.config.x.maintenance_host)
    end

    scenario 'answers 404 for a page that does not exist' do
      visit '/desconhecida'

      expect(page.status_code).to eq(404)
    end

    scenario 'answers 404 for a logistics screen' do
      visit '/vehicles'

      expect(page.status_code).to eq(404)
    end

    scenario 'opens a page from the sidebar on a phone', :js do
      use_mobile_screen
      visit docs_root_path
      find('.navbar-hamburger.d-md-none').click
      within('#sidebarOffcanvas') do
        click_on 'Fretes', match: :first
        click_on 'Ranking de fretes'
      end

      expect(page).to have_current_path('/fretes/ranking')
      expect(page).to have_css('.page-header h1.page-title', text: 'Ranking de fretes')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
