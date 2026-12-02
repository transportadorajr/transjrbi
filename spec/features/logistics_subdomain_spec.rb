require 'rails_helper'

describe 'Logistics subdomain' do
  let!(:tenant) { create(:tenant) }
  let!(:resources) do
    %w[app hr maintenance manifests maintenance_orders employees].index_with { |slug| create(:resource, slug:) }
  end

  def sidebar_items
    within('#sidebar') { all('.nav-link').map { |link| link.text.squish } }
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen of the logistics subdomain' do
      visit '/'

      expect(page).to have_current_path(new_user_session_path)
      expect(URI.parse(page.current_url).host).to eq(Rails.application.config.x.logistics_host)
    end
  end

  context 'when a user without any module access is signed in', flipper: %i[maintenance hr] do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: resources['manifests'])
      create(:access, user: operator, resource: resources['maintenance_orders'])
      create(:access, user: operator, resource: resources['employees'])
      login_as(operator, scope: :user)
    end

    scenario 'enters and sees only the logistics items in the menu' do
      visit root_path

      expect(page).to have_current_path(root_path)
      expect(sidebar_items).to eq(%w[Fiscal Manifestos])
    end

    scenario 'sees only the logistics items on a phone screen', :js do
      use_mobile_screen

      visit root_path
      first('[data-bs-target="#sidebarOffcanvas"]').click

      within('#sidebarOffcanvas') do
        expect(page).to have_link('Manifestos', visible: :all)
        expect(page).to have_no_link('Manutenção', visible: :all)
        expect(page).to have_no_link('RH', visible: :all)
      end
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
end
