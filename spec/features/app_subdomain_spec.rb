require 'rails_helper'

describe 'App subdomain', :app do
  let!(:tenant) { create(:tenant) }
  let!(:resources) do
    %w[app manifests maintenance_orders employees].index_with { |slug| create(:resource, slug:) }
  end

  def sidebar_items
    within('#sidebar') { all('.nav-link').map { |link| link.text.squish } }
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen of the app subdomain' do
      visit '/'

      expect(page).to have_current_path(new_user_session_path)
      expect(URI.parse(page.current_url).host).to eq(Rails.application.config.x.app_host)
    end
  end

  context 'when the owner is signed in', flipper: %i[maintenance hr] do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'sees the logistics, maintenance and HR menus' do
      visit root_path

      expect(sidebar_items).to eq(
        [
          'Fiscal', 'Manifestos', 'Usuários',
          'Manutenção', 'Ordens de serviço',
          'RH', 'Funcionários'
        ],
      )
    end

    scenario 'opens a screen of each module' do
      visit manifests_path
      expect(page).to have_css('h1.page-title', text: 'Manifestos')

      visit maintenance_orders_path
      expect(page).to have_css('h1.page-title', text: 'Ordens de serviço')

      visit employees_path
      expect(page).to have_css('h1.page-title', text: 'Funcionários')
    end

    scenario 'sees the modules in the menu on a phone screen', :js do
      use_mobile_screen

      visit root_path
      first('[data-bs-target="#sidebarOffcanvas"]').click

      within('#sidebarOffcanvas') do
        click_on 'Manutenção'
        click_on 'Ordens de serviço'
      end

      expect(page).to have_css('h1.page-title', text: 'Ordens de serviço')
    end
  end

  context 'when the maintenance and HR flags are off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not show the modules in the menu' do
      visit root_path

      expect(sidebar_items).to eq(%w[Fiscal Manifestos Usuários])
    end

    scenario 'does not open the maintenance orders' do
      visit maintenance_orders_path

      expect(page.status_code).to eq(404)
    end

    scenario 'does not open the employees' do
      visit employees_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when a user with the full access is signed in', flipper: %i[maintenance hr] do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: resources['app'])
      create(:access, user: operator, resource: resources['manifests'])
      create(:access, user: operator, resource: resources['employees'])
      login_as(operator, scope: :user)
    end

    scenario 'sees only the granted items of every module' do
      visit root_path

      expect(sidebar_items).to eq(%W[Fiscal Manifestos RH Funcion\u00E1rios])
    end
  end

  context 'when a user without the full access is signed in', flipper: %i[maintenance hr] do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: resources['manifests'])
      login_as(operator, scope: :user)
    end

    scenario 'is signed out and sent to the login screen' do
      visit manifests_path

      expect(page).to have_current_path(new_user_session_path)
      expect(page).to have_text('Você não possui acesso completo ao sistema. Acesse pelo endereço da logística.')
    end
  end
end
