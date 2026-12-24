require 'rails_helper'

describe 'Removed WhatsApp gateway' do
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }

  before { login_as(owner, scope: :user) }

  shared_examples 'a host without the screens of the user numbers' do
    scenario 'answers 404 to their addresses' do
      %w[/whatsapp_device /whatsapp_connection].each do |path|
        visit path

        expect(page.status_code).to eq(404)
      end
    end
  end

  context 'when on the logistics host' do
    it_behaves_like 'a host without the screens of the user numbers'

    scenario 'does not offer to connect a number in the options menu' do
      visit edit_account_password_path

      expect(page).to have_css('.navbar-dropdown-menu', text: 'Sair', visible: :all)
      expect(page).to have_no_link('Conectar WhatsApp', visible: :all)
    end
  end

  context 'when on the app host', :app do
    let!(:integrations) { create(:resource, slug: 'integrations', name: 'Integrações') }

    it_behaves_like 'a host without the screens of the user numbers'

    scenario 'answers 404 to the integration screen and leaves it out of the menu' do
      visit edit_integrations_atua_account_path

      within('#sidebar') { expect(page).to have_no_link('WhatsApp', exact: true, visible: :all) }

      visit '/integrations/whatsapp_account/edit'

      expect(page.status_code).to eq(404)
    end

    scenario 'answers 404 to the old webhook without storing the message', :inline_jobs do
      data = { id: '3EB0', from: '5511999999999@s.whatsapp.net', type: 'conversation', text: 'Olá!' }

      expect { page.driver.post("#{Capybara.app_host}/webhooks/whatsapp", { event: 'message', data: }.to_json, { 'CONTENT_TYPE' => 'application/json' }) }
        .not_to change(Whatsapp::Message, :count)
      expect(page.status_code).to eq(404)
    end
  end
end
