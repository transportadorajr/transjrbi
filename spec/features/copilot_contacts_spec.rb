require 'rails_helper'

describe 'Copiloto contacts' do
  let(:header) { ['Nome', 'Telefone', 'Perfil', 'Funcionário', 'Motorista', 'Placa padrão', 'Status', 'Ações'] }
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:contacts_resource) { create(:resource, slug: 'copilot_contacts', name: 'Contatos do Copiloto') }

  def choose_option(field, search)
    within("##{field}") do
      find('.select2-trigger').click
      find('.select2-search').fill_in(with: search)
      find('.select2-option', text: search).click
    end
  end

  context 'without a signed in user', :app do
    scenario 'redirects to the login screen' do
      visit copilot_contacts_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'without contacts', :app do
    before { login_as(owner, scope: :user) }

    scenario 'shows the empty state' do
      visit copilot_contacts_path

      expect(Copilot::Contact.count).to eq(0)
      expect(page).to have_text('Nenhum registro encontrado')
      expect(page).to have_no_table
    end
  end

  context 'with contacts', :app do
    let!(:driver) { create(:driver, tenant:, code: 77) }
    let!(:vehicle) { create(:atua_vehicle, tenant:, driver_code: 77, driver_name: 'ANTONIO RAMOS') }
    let!(:employee) { create(:employee, tenant:, name: 'ANTONIO RAMOS FILHO', driver:) }
    let!(:antonio) do
      create(:copilot_contact, tenant:, name: 'Antonio Ramos', phone: '11988887777', profile_type: 'driver', employee:, default_plate: 'ABC1D23')
    end
    let!(:maria) { create(:copilot_contact, tenant:, name: 'Maria Souza', phone: '1133334444') }
    let!(:zeca) { create(:copilot_contact, tenant:, name: 'Zeca Lima', phone: '+15551234567', activated: false) }
    let!(:stranger) { create(:copilot_contact, name: 'Contato de Outra') }

    let(:antonio_row) do
      ['Antonio Ramos (11) 98888-7777', '(11) 98888-7777', 'Motorista', 'ANTONIO RAMOS FILHO', 'ANTONIO RAMOS', 'ABC1D23', 'Ativo', 'Opções Alterar Inativar']
    end
    let(:maria_row) { ['Maria Souza (11) 3333-4444', '(11) 3333-4444', 'Administrativo', '-', '-', '-', 'Ativo', 'Opções Alterar Inativar'] }
    let(:zeca_row) { ['Zeca Lima +15551234567', '+15551234567', 'Administrativo', '-', '-', '-', 'Inativo', 'Opções Alterar Ativar'] }

    before { login_as(owner, scope: :user) }

    scenario 'lists the contacts of the tenant from the menu' do
      visit root_path
      within('#sidebar') { click_on 'Contatos' }

      expect(page).to have_current_path(copilot_contacts_path)
      expect(page).to have_css('h1.page-title', text: 'Contatos do Copiloto')
      expect(Copilot::Contact.count).to eq(4)
      expect(html_table_to_rows).to eq([header, antonio_row, maria_row, zeca_row])
      expect(page).to have_css('.counter-card', text: "Total de contatos\n3")
      expect(page).to have_css('.counter-card', text: "Contatos ativos\n2")
      expect(page).to have_css('.counter-card', text: "Contatos inativos\n1")
      expect(page).to have_no_text('Contato de Outra')
    end

    scenario 'sorts by name' do
      visit copilot_contacts_path(sort: 'name', direction: 'desc')

      expect(Copilot::Contact.count).to eq(4)
      expect(html_table_to_rows).to eq([header, zeca_row, maria_row, antonio_row])
    end

    scenario 'filters by each field' do
      expect(Copilot::Contact.count).to eq(4)

      { { name: 'souza' } => [maria_row], { phone: '(11) 8888-7777' } => [antonio_row], { profile_type: 'driver' } => [antonio_row],
        { status: 'deactivated' } => [zeca_row] }.each do |filters, rows|
        visit copilot_contacts_path(filters)

        expect(html_table_to_rows).to eq([header, *rows])
      end
    end

    scenario 'keeps the counters of both statuses when filtering by status' do
      visit copilot_contacts_path(status: 'active')

      expect(Copilot::Contact.count).to eq(4)
      expect(html_table_to_rows).to eq([header, antonio_row, maria_row])
      expect(page).to have_css('.counter-card', text: "Contatos inativos\n1")
    end

    scenario 'edits a contact' do
      visit copilot_contacts_path
      within("#copilot_contact_#{maria.id}") { first(:link, 'Alterar').click }

      expect(page).to have_field('Telefone', with: '(11) 3333-4444')

      fill_in 'Nome', with: 'Maria Souza Reis'
      fill_in 'Telefone', with: '(31) 97777-6666'
      fill_in 'Placa padrão', with: 'xyz-9876'

      expect { click_on 'Salvar Alterações' }.not_to change(Copilot::Contact, :count)

      expect(page).to have_current_path(copilot_contacts_path)
      expect(page).to have_text('Contato atualizado com sucesso.')
      expect(maria.reload).to have_attributes(name: 'Maria Souza Reis', phone: '5531977776666', default_plate: 'XYZ9876',
                                              profile_type: 'administrative', tenant:)
    end

    scenario 'shows the errors of an invalid edition' do
      visit edit_copilot_contact_path(maria)
      fill_in 'Telefone', with: '(11) 98888-7777'
      click_on 'Salvar Alterações'

      expect(page.status_code).to eq(422)
      expect(page).to have_text('Telefone já está em uso')
      expect(maria.reload.phone).to eq('551133334444')
    end

    scenario 'deactivates and activates a contact' do
      visit copilot_contacts_path
      page.driver.submit :patch, deactivate_copilot_contact_path(maria), {}

      expect(page).to have_text('Registro inativado com sucesso.')
      expect(maria.reload).not_to be_activated

      page.driver.submit :patch, activate_copilot_contact_path(maria), {}

      expect(maria.reload).to be_activated
    end

    scenario 'deactivates a driver contact whose driver was removed' do
      driver.destroy!
      visit copilot_contacts_path
      page.driver.submit :patch, deactivate_copilot_contact_path(antonio), {}

      expect(page).to have_text('Registro inativado com sucesso.')
      expect(antonio.reload).not_to be_activated

      page.driver.submit :patch, activate_copilot_contact_path(antonio), {}

      expect(page).to have_text('Motorista não pode ficar em branco')
      expect(antonio.reload).not_to be_activated
    end

    scenario 'does not reach a contact of another tenant' do
      visit edit_copilot_contact_path(stranger)

      expect(page.status_code).to eq(404)
    end

    scenario 'does not change the status of a contact of another tenant' do
      page.driver.submit :patch, deactivate_copilot_contact_path(stranger), {}

      expect(page.status_code).to eq(404)
      expect(stranger.reload).to be_activated
    end

    scenario 'confirms before deactivating on a phone, without scrolling horizontally', :js do
      use_mobile_screen(width: 360)
      visit copilot_contacts_path

      expect(page).to have_text('(11) 3333-4444', count: 1)
      expect(page).to have_no_css('th', text: 'Telefone')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      within("#copilot_contact_#{maria.id}") { click_on 'Opções' }
      accept_confirm { find('.dropdown-menu.show').click_on('Inativar') }

      expect(page).to have_text('Registro inativado com sucesso.')
      expect(maria.reload).not_to be_activated
    end

    scenario 'filters through the modal', :js do
      visit copilot_contacts_path
      find('[data-bs-target="#filtersModal"], [href="#filtersModal"]').click
      within_modal('#filtersModal') do
        select 'Motorista', from: 'Perfil'
        click_on 'Aplicar'
      end

      expect(page).to have_no_text('Maria Souza')
      expect(Copilot::Contact.count).to eq(4)
      expect(html_table_to_rows).to eq([header.map(&:upcase), ['Antonio Ramos', *antonio_row[1..-2], '']])
    end
  end

  context 'with more contacts than a page', :app do
    let!(:people) { (10..20).map { |number| create(:copilot_contact, tenant:, name: "Pessoa #{number}", phone: "119888877#{number}") } }
    let!(:other) { create(:copilot_contact, tenant:, name: 'Outro Nome') }
    let(:rows) do
      people.reverse.map do |person|
        phone = person.formatted_phone

        ["#{person.name} #{phone}", phone, 'Administrativo', '-', '-', '-', 'Ativo', 'Opções Alterar Inativar']
      end
    end

    before { login_as(owner, scope: :user) }

    scenario 'paginates keeping the filter and the sort' do
      visit copilot_contacts_path(name: 'pessoa', sort: 'name', direction: 'desc')

      expect(Copilot::Contact.count).to eq(12)
      expect(html_table_to_rows).to eq([header, *rows.first(10)])

      within('.table-pagination') { click_on '2' }

      expect(html_table_to_rows).to eq([header, rows.last])
    end
  end

  context 'when creating a contact', :app do
    let!(:employee) { create(:employee, tenant:, name: 'CARLA DIAS') }
    let!(:vehicle) { create(:atua_vehicle, tenant:, driver_code: 80, driver_name: 'BRUNO DIAS') }

    before { login_as(owner, scope: :user) }

    scenario 'creates an administrative contact' do
      visit copilot_contacts_path
      click_on 'Novo Contato'
      fill_in 'Nome', with: 'Carla Dias'
      fill_in 'Telefone', with: '(11) 98888-7777'
      select 'Administrativo', from: 'Perfil'

      expect { click_on 'Cadastrar Contato' }.to change(Copilot::Contact, :count).by(1)

      expect(page).to have_current_path(copilot_contacts_path)
      expect(page).to have_text('Contato cadastrado com sucesso.')
      expect(Copilot::Contact.last).to have_attributes(tenant:, name: 'Carla Dias', phone: '5511988887777', profile_type: 'administrative')
      expect(Copilot::Contact.last).to be_activated
    end

    scenario 'shows the errors of the required fields' do
      visit new_copilot_contact_path

      expect { click_on 'Cadastrar Contato' }.not_to change(Copilot::Contact, :count)

      expect(page).to have_text('Nome não pode ficar em branco')
      expect(page).to have_text('Telefone não pode ficar em branco')
      expect(page).to have_text('Perfil não pode ficar em branco')
    end

    scenario 'creates a driver contact linked to an employee on a phone', :js do
      use_mobile_screen(width: 360)
      visit new_copilot_contact_path

      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      fill_in 'Nome', with: 'Bruno Dias'
      fill_in 'Telefone', with: '11977776666'
      select 'Motorista', from: 'Perfil'
      choose_option('copilot_contact_employee_select', 'CARLA DIAS')
      choose_option('copilot_contact_driver_select', 'BRUNO DIAS (80)')
      click_on 'Cadastrar Contato'

      expect(page).to have_text('Contato cadastrado com sucesso.')
      expect(Copilot::Contact.count).to eq(1)
      expect(Copilot::Contact.last).to have_attributes(tenant:, employee:, phone: '5511977776666', profile_type: 'driver')
      expect(Copilot::Contact.last.driver).to have_attributes(tenant:, code: 80)
    end
  end

  context 'with a user that only reads', :app do
    let!(:reader) { create(:user, tenant:) }
    let!(:contact) { create(:copilot_contact, tenant:, phone: '11988887777') }

    before do
      create(:access, user: reader, resource: app_resource)
      create(:access, user: reader, resource: contacts_resource)
      login_as(reader, scope: :user)
    end

    scenario 'sees the listing without the actions' do
      visit copilot_contacts_path

      expect(page).to have_text('Maria Souza')
      expect(Copilot::Contact.count).to eq(1)
      expect(page).to have_no_link('Novo Contato')
      expect(html_table_to_rows).to eq([header, ['Maria Souza (11) 98888-7777', '(11) 98888-7777', 'Administrativo', '-', '-', '-', 'Ativo', '']])
    end

    scenario 'cannot change a contact' do
      expect { page.driver.submit :post, copilot_contacts_path, { copilot_contact: { name: 'Invasor' } } }.not_to change(Copilot::Contact, :count)

      page.driver.submit :patch, deactivate_copilot_contact_path(contact), {}

      expect(contact.reload).to be_activated
    end
  end

  context 'with a user without access', :app do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      create(:copilot_contact, tenant:)
      login_as(operator, scope: :user)
    end

    scenario 'does not show the contacts' do
      visit copilot_contacts_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_text('Maria Souza')
    end
  end

  context 'when out of the app host' do
    before { login_as(owner, scope: :user) }

    scenario 'does not exist' do
      visit copilot_contacts_path

      expect(page.status_code).to eq(404)
    end
  end
end
