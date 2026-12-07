require 'rails_helper'

describe 'Admin IP blocks', :admin do
  let(:now) { Time.zone.local(2026, 12, 7, 10) }
  let!(:admin_user) { create(:admin_user) }

  before { travel_to(now) }

  context 'when the visitor is not signed in' do
    scenario 'redirects to the login screen' do
      visit admin_ip_blocks_path

      expect(page).to have_current_path(admin_login_path)
    end
  end

  context 'when there are no blocks' do
    before { sign_in_admin(admin_user) }

    scenario 'shows the empty state' do
      within('#sidebar') { click_on 'Bloqueios de IP' }

      expect(page).to have_current_path(admin_ip_blocks_path)
      expect(Admin::IpBlock.count).to eq(0)
      expect(page).to have_no_table
    end
  end

  context 'with blocked, expired and unblocked ranges' do
    let!(:blocked) do
      create(:admin_ip_block, ip_range: '200.150.10.0/24', last_ip: '200.150.10.25', requests_count: 51, blocks_count: 2,
                              blocked_until: now + 40.minutes, updated_at: now - 20.minutes)
    end
    let!(:expired) do
      create(:admin_ip_block, ip_range: '2804:14c:65:1a2b::/64', last_ip: '2804:14c:65:1a2b::9', requests_count: 64,
                              blocked_until: now - 2.hours, updated_at: now - 3.hours)
    end
    let!(:unblocked) do
      create(:admin_ip_block, ip_range: '187.20.30.0/24', last_ip: '187.20.30.4', requests_count: 70,
                              blocked_until: now + 10.minutes, unblocked_at: now - 30.minutes, updated_at: now - 30.minutes)
    end

    before { sign_in_admin(admin_user) }

    scenario 'lists every block, the most recent first, with its counters' do
      visit admin_ip_blocks_path

      expect(Admin::IpBlock.count).to eq(3)
      expect(page).to have_text('Faixas de IP bloqueadas automaticamente por passarem de 50 requisições por segundo.')
      expect(html_table_to_rows).to eq(
        [
          ['Faixa de IP', 'Último IP', 'Requisições no segundo', 'Bloqueios', 'Bloqueada até', 'Desbloqueada em', 'Situação', 'Ações'],
          ['200.150.10.0/24', '200.150.10.25', '51', '2', '07 de dezembro, 10:40', '-', 'Bloqueada', ''],
          ['187.20.30.0/24', '187.20.30.4', '70', '1', '07 de dezembro, 10:10', '07 de dezembro, 09:30', 'Desbloqueada', ''],
          ['2804:14c:65:1a2b::/64', '2804:14c:65:1a2b::9', '64', '1', '07 de dezembro, 08:00', '-', 'Expirada', ''],
        ],
      )
      expect(page).to have_text('3 registros')
      expect(page).to have_link('Desbloquear', href: unblock_admin_ip_block_path(blocked))
      expect(page).to have_no_link('Desbloquear', href: unblock_admin_ip_block_path(unblocked))
    end

    scenario 'sorts the blocks by a column' do
      visit admin_ip_blocks_path
      within('thead') { click_on 'Requisições no segundo' }

      expect(Admin::IpBlock.count).to eq(3)
      expect(html_table_to_rows.drop(1).map { |row| row.values_at(0, 2) }).to eq(
        [['187.20.30.0/24', '70'], ['2804:14c:65:1a2b::/64', '64'], ['200.150.10.0/24', '51']],
      )

      within('thead') { click_on 'Faixa de IP' }

      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['187.20.30.0/24', '200.150.10.0/24', '2804:14c:65:1a2b::/64'])
    end

    scenario 'keeps the sort when filtering' do
      visit admin_ip_blocks_path(sort: 'blocked_until', direction: 'asc')
      select 'Bloqueada', from: 'Situação'
      click_on 'Aplicar Filtros'

      expect(page).to have_current_path(admin_ip_blocks_path, ignore_query: true)
      expect(page.current_url).to include('sort=blocked_until&direction=asc')
      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['200.150.10.0/24'])
    end

    scenario 'filters the blocks by status' do
      visit admin_ip_blocks_path
      select 'Expirada', from: 'Situação'
      click_on 'Aplicar Filtros'

      expect(Admin::IpBlock.count).to eq(3)
      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['2804:14c:65:1a2b::/64'])
    end

    scenario 'filters the blocks by an IP inside the range' do
      visit admin_ip_blocks_path
      fill_in 'IP', with: '187.20.30.200'
      click_on 'Aplicar Filtros'

      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['187.20.30.0/24'])
    end

    scenario 'unblocks a blocked range' do
      visit admin_ip_blocks_path
      click_on 'Desbloquear'

      expect(page).to have_text('Faixa 200.150.10.0/24 desbloqueada.')
      expect(blocked.reload.unblocked_at).to eq(now)
      expect(Admin::IpBlock.blocked_ip?('200.150.10.25')).to be(false)
      expect(html_table_to_rows.second.values_at(0, 6)).to eq(['200.150.10.0/24', 'Desbloqueada'])
    end

    scenario 'refuses to unblock a range that is no longer blocked' do
      page.driver.submit :patch, unblock_admin_ip_block_path(expired), {}

      expect(page).to have_text('Esta faixa de IP não está bloqueada.')
      expect(expired.reload.unblocked_at).to be_nil
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:blocked) { create(:admin_ip_block, ip_range: '200.150.10.0/24') }

    before { sign_in_admin(admin_user) }

    scenario 'keeps the essential columns and unblocks the range' do
      visit admin_ip_blocks_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'FAIXA DE IP')
      expect(page).to have_no_css('th', text: 'ÚLTIMO IP')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      accept_confirm('Desbloquear a faixa 200.150.10.0/24? Ela volta a acessar o sistema na hora.') do
        within("#admin_ip_block_#{blocked.id}") { click_on 'Desbloquear' }
      end

      expect(page).to have_text('Faixa 200.150.10.0/24 desbloqueada.')
      expect(blocked.reload.unblocked_at).to be_present
    end
  end
end
