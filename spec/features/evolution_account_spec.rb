require 'rails_helper'

describe 'Evolution account' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:integrations_resource) { create(:resource, slug: 'integrations', name: 'Integrações') }
  let!(:connection_resource) { create(:resource, slug: 'copilot_connection', name: 'Conexão do Copiloto') }

  context 'without an account', :app do
    before { login_as(owner, scope: :user) }

    scenario 'configures the access from the submenu' do
      visit root_path
      within('#sidebar') { click_on 'Evolution API' }

      expect(page).to have_current_path(edit_integrations_evolution_account_path)
      expect(page).to have_css('h1.page-title', text: 'Integração com Evolution API')

      fill_in 'URL da Evolution API', with: 'https://whatsapp.example.test/'
      fill_in 'Chave global da API', with: 'global-key'

      expect { click_on 'Salvar Integração' }.to change(Evolution::Account, :count).by(1)

      expect(page).to have_current_path(edit_integrations_evolution_account_path)
      expect(page).to have_text('Integração com Evolution API salva com sucesso.')
      expect(tenant.reload.evolution_account).to have_attributes(url: 'https://whatsapp.example.test', api_key: 'global-key')
      expect(Evolution::Instance.default_for(tenant)).to have_attributes(name: 'Copiloto JR', instance_name: 'copiloto-jr', instance_token: nil)
      expect(other_tenant.reload.evolution_account).to be_nil
    end

    scenario 'shows the errors of an incomplete access' do
      visit edit_integrations_evolution_account_path
      fill_in 'URL da Evolution API', with: 'evolution'

      expect { click_on 'Salvar Integração' }.not_to change(Evolution::Account, :count)

      expect(page).to have_text('URL da Evolution API não é válido')
      expect(page).to have_text('Chave global da API não pode ficar em branco')
    end

    scenario 'shows the notice that the system uses the Evolution API' do
      visit edit_integrations_evolution_account_path

      within('#evolution_usage_notice') do
        expect(page).to have_text('Este sistema utiliza a Evolution API para a comunicação do Copiloto JR com o WhatsApp.')
        expect(page).to have_link('Ver a licença da Evolution API', href: IntegrationsHelper::EVOLUTION_LICENSE_URL)
      end
    end

    scenario 'is reached from the connection screen' do
      visit copilot_connection_path
      click_on 'Configurar Evolution API'

      expect(page).to have_current_path(edit_integrations_evolution_account_path)
    end

    scenario 'fits a phone without scrolling horizontally', :js do
      use_mobile_screen(width: 360)
      visit edit_integrations_evolution_account_path

      expect(page).to have_button('Salvar Integração')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'with an account', :app do
    let!(:instance) { create(:evolution_instance, tenant:) }

    before { login_as(owner, scope: :user) }

    scenario 'shows the notice that the system uses the Evolution API' do
      visit edit_integrations_evolution_account_path

      within('#evolution_usage_notice') do
        expect(page).to have_text('Este sistema utiliza a Evolution API para a comunicação do Copiloto JR com o WhatsApp.')
        expect(page).to have_link('Ver a licença da Evolution API', href: IntegrationsHelper::EVOLUTION_LICENSE_URL)
      end
    end

    scenario 'keeps the secrets left blank and never shows them' do
      visit edit_integrations_evolution_account_path

      expect(page).to have_field('URL da Evolution API', with: 'https://whatsapp.example.test')
      expect(page).to have_field('Nome da instância', with: 'copiloto-jr')
      expect(find_field('Chave global da API').value).to be_blank
      expect(find_field('Token da instância').value).to be_blank
      %w[global-api-key instance-token webhook-token].each { |secret| expect(page.body).not_to include(secret) }

      fill_in 'URL da Evolution API', with: 'https://new.example.test'

      expect { click_on 'Salvar Integração' }.not_to change(Evolution::Account, :count)
      expect(page).to have_text('Integração com Evolution API salva com sucesso.')
      expect(tenant.reload.evolution_account).to have_attributes(url: 'https://new.example.test', api_key: 'global-api-key')
      expect(instance.reload).to have_attributes(instance_name: 'copiloto-jr', instance_token: 'instance-token')
    end
  end

  context 'when an operator can only read the integrations', :app do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      create(:access, user: operator, resource: connection_resource, reads: true, creates: false)
      create(:access, user: operator, resource: integrations_resource, reads: true, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'sees neither the submenu nor the link and cannot change the access' do
      visit copilot_connection_path

      expect(page).to have_text('Não configurada')
      expect(page).to have_no_link('Configurar Evolution API')
      expect(page).to have_no_css('#sidebar', text: 'Evolution API')

      visit edit_integrations_evolution_account_path
      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')

      page.driver.submit :patch, integrations_evolution_account_path, { evolution_account: { url: 'https://forged.example.test', api_key: 'forged' } }
      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(Evolution::Account.count).to eq(0)
    end
  end

  context 'when the owner opens it on the logistics host' do
    before { login_as(owner, scope: :user) }

    scenario 'answers not found' do
      visit edit_integrations_evolution_account_path

      expect(page.status_code).to eq(404)
    end
  end
end
