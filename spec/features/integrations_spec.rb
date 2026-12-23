require 'rails_helper'

describe 'Integrations' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:integrations_resource) { create(:resource, slug: 'integrations', name: 'Integrações') }

  def sidebar_items
    within('#sidebar') { all('.nav-link').map { |link| link.text.squish } }
  end

  def account_status
    find('.form-card-header').text.squish
  end

  def open_submenu(name)
    visit root_path
    within('#sidebar') { click_on name }
  end

  context 'without a signed in user', :app do
    scenario 'redirects to the login screen' do
      visit edit_integrations_atua_account_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in on the app host', :app do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'with only the TomTom integration configured' do
      let!(:tomtom_account) { create(:tomtom_account, tenant:, api_key: 'tenant-tomtom-key', updated_at: Time.zone.local(2026, 12, 10, 9, 30)) }

      before { create(:atua_account, tenant: other_tenant) }

      scenario 'opens every integration from its own submenu with its status and without its secrets' do
        { 'Atua' => edit_integrations_atua_account_path, 'WhatsApp' => edit_integrations_whatsapp_account_path,
          'Cloudflare R2' => edit_integrations_r2_account_path, 'OpenAI' => edit_integrations_open_ai_account_path }.each do |name, path|
          open_submenu(name)

          expect(page).to have_current_path(path)
          expect(page).to have_css('h1.page-title', text: "Integração com #{name}")
          expect(page).to have_css('#sidebar .active', text: name)
          expect(account_status).to eq('Não configurada')
        end

        open_submenu('TomTom')

        expect(page).to have_current_path(edit_integrations_tomtom_account_path)
        expect(account_status).to eq('Configurada Alterada em 10/12/2026 09:30')
        expect(page.html).not_to include('tenant-tomtom-key')
        expect(sidebar_items).not_to include('Configurações')
        expect(Tomtom::Account.where(tenant:).count).to eq(1)
        expect(Atua::Account.where(tenant:).count).to eq(0)
      end

      scenario 'redirects the address of the old screen to the first integration' do
        visit '/integrations'

        expect(page).to have_current_path(edit_integrations_atua_account_path)
      end
    end

    context 'without an Atua account' do
      scenario 'configures the Atua access' do
        open_submenu('Atua')

        expect(page).to have_current_path(edit_integrations_atua_account_path)

        fill_in 'URL da Atua', with: ' https://transjr.atua.com.br/adm/ '
        fill_in 'Usuário', with: 'transjr'
        fill_in 'atua_account_password', with: 'secret-password'
        fill_in 'Hash do dispositivo', with: 'device-hash'

        expect { click_on 'Salvar Integração' }.to change(Atua::Account, :count).by(1)

        expect(page).to have_current_path(edit_integrations_atua_account_path)
        expect(page).to have_text('Integração com Atua salva com sucesso.')
        expect(account_status).to start_with('Configurada')

        account = tenant.reload.atua_account
        expect(account).to have_attributes(url: 'https://transjr.atua.com.br/adm', username: 'transjr', password: 'secret-password',
                                           device_cookie: nil, device_hash: 'device-hash')
        expect(other_tenant.reload.atua_account).to be_nil
      end

      scenario 'shows the errors of an incomplete access' do
        visit edit_integrations_atua_account_path
        fill_in 'URL da Atua', with: 'atua'

        expect { click_on 'Salvar Integração' }.not_to change(Atua::Account, :count)

        expect(page).to have_text('URL da Atua não é válido')
        expect(page).to have_text('Usuário não pode ficar em branco')
        expect(page).to have_text('Senha não pode ficar em branco')
      end
    end

    context 'with an Atua account' do
      let!(:account) do
        create(:atua_account, tenant:, url: 'https://old.atua.com.br/adm', username: 'old', password: 'old-password', device_cookie: 'old-cookie')
      end

      scenario 'keeps the secrets left blank and never shows them' do
        visit edit_integrations_atua_account_path

        expect(page).to have_field('URL da Atua', with: 'https://old.atua.com.br/adm')
        expect(find_field('Senha').value).to be_blank
        expect(find_field('Token do dispositivo').value).to be_blank
        expect(page).to have_no_text('old-password')
        expect(page).to have_no_text('old-cookie')

        fill_in 'Usuário', with: 'new'

        expect { click_on 'Salvar Integração' }.not_to change(Atua::Account, :count)

        expect(page).to have_text('Integração com Atua salva com sucesso.')
        expect(account.reload).to have_attributes(username: 'new', password: 'old-password', device_cookie: 'old-cookie')
      end

      scenario 'configures the mailbox that receives the code and never shows its password' do
        visit edit_integrations_atua_account_path
        fill_in 'E-mail que recebe o código', with: 'integracao@transjr.test'
        fill_in 'Senha de app do Gmail', with: 'abcd efgh ijkl mnop'
        fill_in 'Remetente do código', with: 'codigo@atua.test'

        expect { click_on 'Salvar Integração' }.not_to change(Atua::Account, :count)

        expect(page).to have_text('Integração com Atua salva com sucesso.')
        expect(account.reload).to have_attributes(mailbox_address: 'integracao@transjr.test', mailbox_password: 'abcdefghijklmnop',
                                                  mailbox_sender: 'codigo@atua.test')

        visit edit_integrations_atua_account_path
        expect(page).to have_field('E-mail que recebe o código', with: 'integracao@transjr.test')
        expect(find_field('Senha de app do Gmail').value).to be_blank
      end
    end

    context 'without a WhatsApp account' do
      scenario 'configures the WhatsApp tokens' do
        visit edit_integrations_whatsapp_account_path
        fill_in 'Token da API', with: 'api-token'
        fill_in 'Token do webhook', with: 'webhook-token'

        expect { click_on 'Salvar Integração' }.to change(Whatsapp::Account, :count).by(1)

        expect(page).to have_text('Integração com WhatsApp salva com sucesso.')
        expect(tenant.reload.whatsapp_account).to have_attributes(url: nil, api_token: 'api-token', webhook_token: 'webhook-token', admin_token: nil)
      end
    end

    context 'without a TomTom account' do
      scenario 'configures the TomTom key' do
        visit edit_integrations_tomtom_account_path
        fill_in 'Chave da API', with: 'tomtom-key'

        expect { click_on 'Salvar Integração' }.to change(Tomtom::Account, :count).by(1)

        expect(page).to have_text('Integração com TomTom salva com sucesso.')
        expect(tenant.reload.tomtom_account.api_key).to eq('tomtom-key')
      end
    end

    context 'without an OpenAI account' do
      scenario 'configures the OpenAI key with the cheapest model filled in' do
        open_submenu('OpenAI')

        expect(page).to have_current_path(edit_integrations_open_ai_account_path)
        expect(page).to have_field('Modelo', with: 'gpt-6-luna')

        fill_in 'Chave da API', with: 'open-ai-key'

        expect { click_on 'Salvar Integração' }.to change(OpenAi::Account, :count).by(1)

        expect(page).to have_current_path(edit_integrations_open_ai_account_path)
        expect(page).to have_text('Integração com OpenAI salva com sucesso.')
        expect(account_status).to start_with('Configurada')
        expect(tenant.reload.open_ai_account).to have_attributes(api_key: 'open-ai-key', default_model: 'gpt-6-luna')
        expect(other_tenant.reload.open_ai_account).to be_nil
      end

      scenario 'shows the errors of an incomplete access' do
        visit edit_integrations_open_ai_account_path
        fill_in 'Modelo', with: ''

        expect { click_on 'Salvar Integração' }.not_to change(OpenAi::Account, :count)

        expect(page).to have_text('Chave da API não pode ficar em branco')
        expect(page).to have_text('Modelo não pode ficar em branco')
      end
    end

    context 'with an OpenAI account' do
      let!(:account) { create(:open_ai_account, tenant:, api_key: 'old-key') }

      scenario 'changes the model and keeps the key, which is never shown' do
        visit edit_integrations_open_ai_account_path

        expect(find_field('Chave da API').value).to be_blank
        expect(page.html).not_to include('old-key')

        fill_in 'Modelo', with: 'gpt-6.1-terra'

        expect { click_on 'Salvar Integração' }.not_to change(OpenAi::Account, :count)

        expect(page).to have_text('Integração com OpenAI salva com sucesso.')
        expect(account.reload).to have_attributes(api_key: 'old-key', default_model: 'gpt-6.1-terra')
      end

      scenario 'saves the token prices in dollars' do
        visit edit_integrations_open_ai_account_path

        expect(page).to have_css('.input-group-text', text: 'US$', count: 2)

        fill_in 'Preço dos tokens de entrada', with: '0,25'
        fill_in 'Preço dos tokens de saída', with: '2,00'
        click_on 'Salvar Integração'

        expect(page).to have_text('Integração com OpenAI salva com sucesso.')
        expect(page).to have_field('Preço dos tokens de entrada', with: '0,25')
        expect(account.reload).to have_attributes(api_key: 'old-key', input_token_price_cents: 25, output_token_price_cents: 200)
      end
    end

    context 'without a Cloudflare R2 account' do
      before { stub_r2_credentials }

      scenario 'configures the R2 account and bucket' do
        open_submenu('Cloudflare R2')

        expect(page).to have_current_path(edit_integrations_r2_account_path)

        fill_in 'ID da conta Cloudflare', with: ' 0123456789abcdef0123456789abcdef '
        fill_in 'Bucket', with: 'river-images'

        expect { click_on 'Salvar Integração' }.to change(R2::Account, :count).by(1)

        expect(page).to have_current_path(edit_integrations_r2_account_path)
        expect(page).to have_text('Integração com Cloudflare R2 salva com sucesso.')
        expect(account_status).to start_with('Configurada')
        expect(tenant.reload.r2_account).to have_attributes(account_id: '0123456789abcdef0123456789abcdef', bucket: 'river-images')
        expect(other_tenant.reload.r2_account).to be_nil
      end

      scenario 'shows the errors of an invalid account' do
        visit edit_integrations_r2_account_path
        fill_in 'ID da conta Cloudflare', with: 'my-account'

        expect { click_on 'Salvar Integração' }.not_to change(R2::Account, :count)

        expect(page).to have_text('ID da conta Cloudflare não é válido')
        expect(page).to have_text('Bucket não pode ficar em branco')
      end
    end

    context 'with a Cloudflare R2 account and without the credentials' do
      let!(:account) { create(:r2_account, tenant:, bucket: 'old-bucket') }

      before { stub_r2_credentials(access_key_id: nil, secret_access_key: nil) }

      scenario 'shows the integration as not configured until the keys are in the credentials' do
        visit edit_integrations_r2_account_path

        expect(account_status).to start_with('Não configurada')
        expect(page).to have_field('ID da conta Cloudflare', with: account.account_id)
        expect(page).to have_field('Bucket', with: 'old-bucket')

        fill_in 'Bucket', with: 'new-bucket'

        expect { click_on 'Salvar Integração' }.not_to change(R2::Account, :count)

        expect(page).to have_text('Integração com Cloudflare R2 salva com sucesso.')
        expect(account.reload.bucket).to eq('new-bucket')
      end
    end
  end

  context 'when an operator with read access is signed in on the app host', :app do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      create(:access, user: operator, resource: integrations_resource, reads: true, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'does not see the submenus nor open an integration' do
      visit root_path

      expect(sidebar_items).not_to include('Atua', 'TomTom', 'Cloudflare R2', 'OpenAI')

      visit edit_integrations_tomtom_account_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end

    scenario 'cannot change an integration through a forged request' do
      page.driver.submit :patch, integrations_tomtom_account_path, { tomtom_account: { api_key: 'forged-key' } }

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(Tomtom::Account.count).to eq(0)
    end
  end

  context 'when an operator without the resource is signed in on the app host', :app do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      login_as(operator, scope: :user)
    end

    scenario 'does not see the menu item nor open the screen' do
      visit root_path

      expect(sidebar_items).not_to include('Integrações', 'Atua')

      visit edit_integrations_atua_account_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end
  end

  context 'when the owner opens it on the logistics host' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'answers not found' do
      visit '/integrations'
      expect(page.status_code).to eq(404)

      visit edit_integrations_atua_account_path
      expect(page.status_code).to eq(404)
    end
  end

  context 'when the screen is opened on a phone', :app, :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'stacks the Atua fields without scrolling horizontally' do
      visit edit_integrations_atua_account_path
      use_mobile_screen

      expect(page).to have_button('Salvar Integração')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'stacks the OpenAI fields without scrolling horizontally' do
      visit edit_integrations_open_ai_account_path
      use_mobile_screen

      expect(page).to have_field('Chave da API')
      expect(find_field('Modelo')['autocapitalize']).to eq('none')
      expect(page.evaluate_script("document.querySelector('#open_ai_account_default_model').getBoundingClientRect().top > " \
                                  "document.querySelector('#open_ai_account_api_key').getBoundingClientRect().bottom")).to be(true)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'stacks the Cloudflare R2 fields without scrolling horizontally' do
      visit edit_integrations_r2_account_path
      use_mobile_screen

      expect(page).to have_field('ID da conta Cloudflare')
      expect(page).to have_field('Bucket')
      expect(page.evaluate_script("document.querySelector('#r2_account_bucket').getBoundingClientRect().top > " \
                                  "document.querySelector('#r2_account_account_id').getBoundingClientRect().bottom")).to be(true)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
