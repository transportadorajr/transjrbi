require 'rails_helper'

describe 'WhatsApp device' do
  let(:api_url) { 'https://whatsapp.example.test' }
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:, user_type: 'owner') }
  let!(:other_user) { create(:user, tenant:, user_type: 'operator') }

  before do
    allow(Whatsapp).to receive_messages(url: api_url, admin_token: 'admin-token', webhook_token: 'webhook-token')
    login_as(user, scope: :user)
  end

  def stub_connection(status, qr: nil)
    stub_request(:get, "#{api_url}/status").to_return(body: { status: 'ok', connection: status }.to_json)
    stub_request(:get, "#{api_url}/qr-code").to_return(body: { qr: }.to_json)
  end

  context 'without a signed in user' do
    before { logout(:user) }

    scenario 'redirects to the login screen' do
      visit whatsapp_device_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'without a device' do
    before do
      stub_request(:post, "#{api_url}/clients").to_return(status: 201, body: { id: 'client-1', apiToken: 'device-token' }.to_json)
      stub_connection('qr', qr: '2@code')
    end

    scenario 'connects the own device on a phone, from the QR code to the connected state', :js do
      use_mobile_screen
      visit whatsapp_device_path

      expect(page).to have_text('todas as mensagens recebidas em conversas privadas deste número ficam gravadas')
      click_on 'Conectar dispositivo'

      expect(page).to have_css('img.whatsapp-qr-code')
      expect(Whatsapp::Device.count).to eq(1)
      expect(Whatsapp::Device.last).to have_attributes(user:, tenant:, external_id: 'client-1', api_token: 'device-token')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      stub_connection('open')

      expect(page).to have_text('O seu WhatsApp está conectado ao sistema.')
      expect(page).to have_no_css('img.whatsapp-qr-code')
    end

    scenario 'warns when the API does not answer' do
      stub_request(:post, "#{api_url}/clients").to_return(status: 503, body: { error: 'Admin API disabled' }.to_json)

      page.driver.submit :post, whatsapp_device_path, {}

      expect(page).to have_text('Não foi possível iniciar a conexão com o WhatsApp.')
      expect(user.reload.whatsapp_device).to be_nil.or(have_attributes(registered?: false))
    end

    scenario 'does not call the API from the connection screen' do
      visit whatsapp_connection_path

      expect(page).to have_text('Conexão indisponível')
      expect(WebMock).not_to have_requested(:get, "#{api_url}/status")
    end
  end

  context 'with a connected device' do
    let!(:device) { create(:whatsapp_device, user:, external_id: 'client-1') }
    let!(:other_device) { create(:whatsapp_device, user: other_user, external_id: 'client-2') }

    scenario 'disconnects only the own device', :js do
      stub_connection('open')
      stub_request(:delete, "#{api_url}/clients/client-1").to_return(status: 204)
      visit whatsapp_device_path

      expect(page).to have_text('Conectado')
      accept_confirm { click_on 'Desconectar dispositivo' }

      expect(page).to have_text('Dispositivo desconectado com sucesso.')
      expect(device.reload).not_to be_registered
      expect(other_device.reload).to be_registered
    end

    scenario 'keeps the device when the API refuses the disconnection' do
      stub_request(:delete, "#{api_url}/clients/client-1").to_return(status: 500)

      page.driver.submit :delete, whatsapp_device_path, {}

      expect(page).to have_text('Não foi possível desconectar o dispositivo.')
      expect(device.reload).to be_registered
    end

    scenario 'shows the failure and does not let the browser store the QR code' do
      stub_request(:get, "#{api_url}/status").to_return(status: 502)
      visit whatsapp_connection_path

      expect(page).to have_text('Conexão indisponível')
      expect(page.response_headers['Cache-Control']).to include('no-store')
    end

    scenario 'records the QR code request without the code' do
      stub_connection('qr', qr: '2@secret/code+1==')
      visit whatsapp_connection_path

      expect(page).to have_css('img.whatsapp-qr-code')
      expect(Admin::HttpRequest.whatsapp.count).to eq(2)
      expect(Admin::HttpRequest.whatsapp.pluck(:response_body).join).not_to include('2@secret')
    end
  end

  context 'when a user with a device is deactivated' do
    let!(:other_device) { create(:whatsapp_device, user: other_user) }

    scenario 'disconnects the device in the background' do
      expect { page.driver.submit :delete, user_path(other_user), {} }.to have_enqueued_job(Whatsapp::DisconnectDeviceJob).with(other_device)

      expect(other_user.reload).not_to be_activated
    end
  end

  shared_examples 'a host with the device screen' do
    scenario 'reaches the screen from the options menu' do
      visit whatsapp_device_path

      expect(page).to have_css('.page-title', text: 'Conectar WhatsApp')
      expect(page).to have_link('Conectar WhatsApp', href: whatsapp_device_path, visible: :all)
    end
  end

  context 'when on the logistics host' do
    it_behaves_like 'a host with the device screen'
  end

  context 'when on the app host', :app do
    it_behaves_like 'a host with the device screen'
  end

  context 'when on the maintenance host', :maintenance do
    before { Flipper.enable(:maintenance) }

    it_behaves_like 'a host with the device screen'
  end

  context 'when on the HR host', :hr do
    before { Flipper.enable(:hr) }

    it_behaves_like 'a host with the device screen'
  end

  context 'when on the admin host', :admin do
    scenario 'does not expose the screen' do
      visit whatsapp_device_path

      expect(page.status_code).to eq(404)
    end
  end
end
