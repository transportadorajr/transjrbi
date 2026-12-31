require 'rails_helper'

describe 'Copiloto connection' do
  let(:api_url) { 'https://whatsapp.example.test' }
  let(:state_url) { "#{api_url}/instance/connectionState/copiloto-jr" }
  let(:connect_url) { "#{api_url}/instance/connect/copiloto-jr" }
  let(:create_url) { "#{api_url}/instance/create" }
  let(:logout_url) { "#{api_url}/instance/logout/copiloto-jr" }
  let(:webhook_url) { "#{api_url}/webhook/set/copiloto-jr" }
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:connection_resource) { create(:resource, slug: 'copilot_connection', name: 'Conexão do Copiloto') }

  def stub_state(state)
    stub_request(:get, state_url).to_return(body: { instance: { instanceName: 'copiloto-jr', state: } }.to_json)
  end

  before do
    stub_request(:post, webhook_url).to_return(status: 201, body: { enabled: true }.to_json)
    stub_request(:get, connect_url).to_return(body: { code: '2@secret/code+1==', base64: 'data:image/png;base64,secretimage' }.to_json)
  end

  context 'without a signed in user', :app do
    let!(:instance) { create(:evolution_instance, tenant:) }

    scenario 'redirects to the login screen' do
      visit copilot_number_connection_path(instance)

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'without the Evolution API configured', :app do
    let!(:other_instance) { create(:evolution_instance, url: api_url) }
    let!(:instance) { create(:evolution_instance, tenant:, url: nil) }

    before { login_as(owner, scope: :user) }

    scenario 'tells that the access is missing without calling the API' do
      visit root_path
      within('#sidebar') { click_on 'Números do WhatsApp' }
      within("#evolution_instance_#{instance.id}") { first(:link, 'Conexão').click }

      expect(page).to have_current_path(copilot_number_connection_path(instance))
      expect(page).to have_css('h1.page-title', text: 'Conexão: Copiloto JR')
      expect(page).to have_text('Não configurada')
      expect(page).to have_no_button('Gerar QR Code')

      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Conexão indisponível')
      expect(WebMock).not_to have_requested(:any, /whatsapp\.example\.test/)
    end

    scenario 'refuses to generate a QR code' do
      page.driver.submit :post, copilot_number_connection_path(instance), {}

      expect(page).to have_text('Configuração da Evolution API incompleta')
      expect(WebMock).not_to have_requested(:any, /whatsapp\.example\.test/)
    end
  end

  context 'without an instance', :app do
    let!(:instance) { create(:evolution_instance, tenant:, url: api_url, instance_token: nil, webhook_token: nil) }

    before do
      stub_request(:get, state_url).to_return(status: 404, body: { error: 'Not Found' }.to_json)
      stub_request(:post, create_url).to_return do
        stub_state('connecting')
        { status: 201, body: { instance: { instanceName: 'copiloto-jr' } }.to_json }
      end
      login_as(owner, scope: :user)
    end

    scenario 'connects the number on a phone, from the button to the connected state', :js do
      use_mobile_screen(width: 360)
      visit copilot_number_connection_path(instance)

      expect(page).to have_text('Desconectado')
      click_on 'Gerar QR Code'

      expect(page).to have_css('img.whatsapp-qr-code')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      expect(instance.reload).to have_attributes(instance_name: 'copiloto-jr', instance_token: be_present, webhook_token: be_present)
      expect(WebMock).to have_requested(:post, create_url).once
      expect(WebMock).to have_requested(:post, webhook_url).once

      stub_state('open')

      expect(page).to have_text('O número está conectado ao WhatsApp.')
      expect(page).to have_no_css('img.whatsapp-qr-code')
    end
  end

  context 'with an instance', :app do
    let!(:instance) do
      create(:evolution_instance, tenant:, url: api_url, connection_status_type: :open, connection_changed_at: Time.zone.local(2026, 12, 20, 8))
    end

    before { login_as(owner, scope: :user) }

    scenario 'shows since when the number is connected' do
      stub_state('open')
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Conectado')
      expect(page).to have_text('Desde 20/12/2026 08:00')
      expect(page).to have_no_button('Gerar QR Code')
    end

    scenario 'disconnects the number on a phone after the confirmation', :js do
      stub_state('open')
      stub_request(:delete, logout_url).to_return do
        stub_state('close')
        { body: { status: 'SUCCESS' }.to_json }
      end
      use_mobile_screen(width: 360)
      visit copilot_number_connection_path(instance)

      accept_confirm(/Deseja desconectar o número Copiloto JR\?/) { click_on 'Desconectar' }

      expect(page).to have_text('Número desconectado com sucesso.')
      expect(page).to have_button('Gerar QR Code')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      expect(instance.reload).to have_attributes(connection_status_type: 'closed', instance_token: 'instance-token')
      expect(WebMock).to have_requested(:delete, logout_url).once
    end

    scenario 'notices on the open screen that the number was disconnected on the phone', :js do
      stub_const('CopilotConnectionsHelper::COPILOT_WATCH_INTERVAL', 200)
      stub_state('open')
      visit copilot_number_connection_path(instance)

      expect(page).to have_button('Desconectar')
      stub_state('close')

      expect(page).to have_button('Gerar QR Code')
      expect(page).to have_no_button('Desconectar')
    end

    scenario 'warns when the number cannot be disconnected' do
      stub_state('open')
      stub_request(:delete, logout_url).to_return(status: 503)
      page.driver.submit :delete, copilot_number_connection_path(instance), {}

      expect(page).to have_text('Não foi possível desconectar o número.')
      expect(instance.reload).to be_connection_open
    end

    scenario 'offers a new QR code when the number is disconnected, without starting the connection by itself' do
      stub_state('close')
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Desconectado')
      expect(page).to have_button('Gerar QR Code')
      expect(WebMock).not_to have_requested(:get, connect_url)
    end

    scenario 'neither records the QR code nor lets the browser store it' do
      stub_state('connecting')
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_css('img.whatsapp-qr-code')
      expect(page.response_headers['Cache-Control']).to include('no-store')
      expect(Admin::HttpRequest.evolution.count).to eq(2)
      expect(Admin::HttpRequest.evolution.map(&:attributes).to_json).not_to match(/2@secret|secretimage/)
    end

    scenario 'keeps the screen with the QR code out of the Turbo cache' do
      visit copilot_number_connection_path(instance)

      expect(page).to have_css('meta[name="turbo-cache-control"][content="no-cache"]', visible: :all)
    end

    scenario 'shows the failure when the API does not answer' do
      stub_request(:get, state_url).to_return(status: 502)
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Conexão indisponível')
      expect(page).to have_link('Verificar novamente', href: copilot_number_connection_status_path(instance))
    end

    scenario 'warns when the QR code cannot be generated' do
      stub_state('close')
      stub_request(:get, connect_url).to_return(status: 503)
      page.driver.submit :post, copilot_number_connection_path(instance), {}

      expect(page).to have_text('Não foi possível gerar o QR Code.')
    end
  end

  context 'with a lost connection being restored', :app do
    let!(:instance) { create(:evolution_instance, tenant:, url: api_url, connection_status_type: :connecting, connection_lost_at: Time.current) }

    before do
      stub_state('connecting')
      login_as(owner, scope: :user)
    end

    scenario 'does not show a QR code' do
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Reconectando')
      expect(page).to have_no_css('img.whatsapp-qr-code')
      expect(WebMock).not_to have_requested(:get, connect_url)
    end
  end

  context 'when an operator can only read', :app do
    let!(:instance) { create(:evolution_instance, tenant:, url: api_url) }
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      create(:access, user: operator, resource: connection_resource, reads: true, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'sees the state without the QR code' do
      stub_state('connecting')
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Aguardando leitura')
      expect(page).to have_no_css('img.whatsapp-qr-code')
      expect(WebMock).not_to have_requested(:get, connect_url)
    end

    scenario 'cannot generate a QR code through the screen nor a forged request' do
      stub_state('close')
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Desconectado')
      expect(page).to have_no_button('Gerar QR Code')

      page.driver.submit :post, copilot_number_connection_path(instance), {}

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(WebMock).not_to have_requested(:post, webhook_url)
      expect(WebMock).not_to have_requested(:get, connect_url)
    end
  end

  context 'when an operator can only read a connected number', :app do
    let!(:instance) { create(:evolution_instance, tenant:, url: api_url, connection_status_type: :open) }
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      create(:access, user: operator, resource: connection_resource, reads: true, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'cannot disconnect it through the screen nor a forged request' do
      stub_state('open')
      visit copilot_number_connection_status_path(instance)

      expect(page).to have_text('Conectado')
      expect(page).to have_no_button('Desconectar')

      page.driver.submit :delete, copilot_number_connection_path(instance), {}

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(WebMock).not_to have_requested(:delete, logout_url)
    end
  end

  context 'when an operator has no access', :app do
    let!(:instance) { create(:evolution_instance, tenant:) }
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      login_as(operator, scope: :user)
    end

    scenario 'sees neither the menu nor the screens' do
      visit root_path
      expect(page).to have_css('#sidebar')
      expect(page).to have_no_css('#sidebar', text: 'Copiloto JR')

      [copilot_numbers_path, copilot_number_connection_path(instance), copilot_number_connection_status_path(instance)].each do |path|
        visit path
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end
  end

  context 'when the owner opens it on the logistics host' do
    let!(:instance) { create(:evolution_instance, tenant:) }

    before { login_as(owner, scope: :user) }

    scenario 'answers not found' do
      [copilot_number_connection_path(instance), copilot_number_connection_status_path(instance)].each do |path|
        visit path
        expect(page.status_code).to eq(404)
      end

      page.driver.submit :delete, copilot_number_connection_path(instance), {}

      expect(page.status_code).to eq(404)
    end
  end
end
