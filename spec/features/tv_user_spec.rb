require 'rails_helper'

describe 'TV user' do
  let!(:tenant) { create(:tenant) }
  let!(:customer_groups) { create(:resource, name: 'Grupos de clientes', slug: 'customer_groups', writable: true) }
  let!(:freight_billing) { create(:resource, name: 'Faturamento', slug: 'freight_billing', writable: false) }

  context 'when the owner creates a TV user' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'creates the user with the TV profile and sends the account confirmation e-mail', :inline_jobs do
      visit new_user_path

      fill_in 'Nome', with: 'TV Sala Logística'
      fill_in 'E-mail', with: 'tv.logistica@transjrbi.com.br'
      select 'TV', from: 'Perfil'

      expect { click_on 'Cadastrar Usuário' }
        .to change(User, :count).by(1)
        .and change { ActionMailer::Base.deliveries.count }.by(1)

      user = User.last
      expect(user.tenant).to eq(tenant)
      expect(user.name).to eq('TV Sala Logística')
      expect(user.email).to eq('tv.logistica@transjrbi.com.br')
      expect(user.user_type).to eq('tv')
      expect(ActionMailer::Base.deliveries.last.to).to eq(['tv.logistica@transjrbi.com.br'])

      visit users_path

      expect(page).to have_css('.badge', text: 'TV')
    end
  end

  context 'when a TV user is signed in' do
    let!(:tv) { create(:user, tenant:, name: 'TV Sala Logística', user_type: :tv) }
    let!(:customer_group) { create(:customer_group, tenant:, name: 'TERRAFEC') }

    before do
      create(:access, user: tv, resource: customer_groups, reads: true, creates: true)
      create(:access, user: tv, resource: freight_billing, reads: true)
      login_as(tv, scope: :user)
    end

    scenario 'reloads every listing at the same interval of the freight billing' do
      visit customer_groups_path

      expect(find('body')['data-controller']).to eq('sidebar auto-refresh')
      expect(find('body')['data-auto-refresh-interval-value']).to eq('300000')
      expect(find('body')['data-sidebar-collapsed-value']).to eq('true')
    end

    scenario 'reloads the freight billing only once' do
      visit freight_billing_path

      expect(find('body')['data-auto-refresh-interval-value']).to eq('300000')
      expect(page).to have_css('[data-controller~="auto-refresh"]', count: 1)
    end

    scenario 'only reads the screens it has access to' do
      visit customer_groups_path

      expect(html_table_to_rows).to eq(
        [
          ['Nome', 'Clientes', 'Termos', 'Status', 'Ações'],
          ['TERRAFEC', '0', 'Sem termos', 'Ativo', ''],
        ],
      )
      expect(CustomerGroup.count).to eq(1)
      expect(page).to have_link(href: customer_group_path(customer_group))
      expect(page).to have_no_link(href: edit_customer_group_path(customer_group))
      expect(page).to have_no_link('Novo Grupo')

      visit new_customer_group_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_field('Nome')
    end

    scenario 'cannot create a record even with a write access' do
      expect do
        page.driver.submit :post, customer_groups_path, { customer_group: { name: 'USIMINAS' } }
      end.not_to change(CustomerGroup, :count)

      expect(CustomerGroup.count).to eq(1)
    end

    scenario 'cannot manage the users of the tenant' do
      visit new_user_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(User.count).to eq(1)
    end

    scenario 'starts with the menu collapsed', :js do
      visit customer_groups_path

      expect(page).to have_css('.sidebar-desktop.sidebar-collapsed')
    end

    scenario 'shows the new records after the automatic reload', :js do
      visit customer_groups_path

      expect(page).to have_text('TERRAFEC')

      create(:customer_group, tenant:, name: 'USIMINAS')
      page.execute_script("document.body.dataset.autoRefreshIntervalValue = '100'")

      expect(page).to have_text('USIMINAS')
      expect(html_table_to_rows).to eq(
        [
          %w[NOME CLIENTES TERMOS STATUS AÇÕES],
          ['TERRAFEC', '0', 'Sem termos', 'Ativo', ''],
          ['USIMINAS', '0', 'Sem termos', 'Ativo', ''],
        ],
      )
      expect(page).to have_current_path(customer_groups_path)
      expect(CustomerGroup.count).to eq(2)
    end

    scenario 'keeps the menu hidden behind the toggle on a phone', :js do
      visit customer_groups_path
      use_mobile_screen

      expect(page).to have_no_css('.sidebar-desktop', visible: :visible)
      expect(page).to have_text('TERRAFEC')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, user_type: :operator) }

    before do
      create(:access, user: operator, resource: customer_groups, reads: true)
      login_as(operator, scope: :user)
    end

    scenario 'keeps the menu expanded and does not reload the listings' do
      visit customer_groups_path

      expect(find('body')['data-controller']).to eq('sidebar')
      expect(find('body')['data-auto-refresh-interval-value']).to be_nil
      expect(find('body')['data-sidebar-collapsed-value']).to be_nil
    end
  end
end
