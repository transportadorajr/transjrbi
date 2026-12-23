require 'rails_helper'

describe 'Copiloto frequent questions' do
  let(:header) { %w[Pergunta Resposta Categoria Status Ações] }
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:faqs_resource) { create(:resource, slug: 'copilot_faqs', name: 'Perguntas do Copiloto') }

  context 'without a signed in user', :app do
    scenario 'redirects to the login screen' do
      visit copilot_faqs_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'without questions', :app do
    before { login_as(owner, scope: :user) }

    scenario 'shows the empty state' do
      visit copilot_faqs_path

      expect(Copilot::Faq.count).to eq(0)
      expect(page).to have_text('Nenhum registro encontrado')
      expect(page).to have_no_table
    end
  end

  context 'with questions', :app do
    let!(:receipt) { create(:copilot_faq, tenant:) }
    let!(:vacation) { create(:copilot_faq, tenant:, question: 'Quando tiro férias?', answer: 'Procure o RH.', category: 'Pessoal') }
    let!(:uniform) { create(:copilot_faq, tenant:, question: 'Tem uniforme?', answer: 'No almoxarifado.', category: nil, activated: false) }
    let!(:stranger) { create(:copilot_faq, question: 'Pergunta de outra empresa?', category: 'Alheia') }

    let(:receipt_row) do
      ['Onde envio o comprovante de entrega? Documentos', 'Entregue o comprovante no administrativo.', 'Documentos', 'Ativa', 'Opções Alterar Inativar']
    end
    let(:vacation_row) { ['Quando tiro férias? Pessoal', 'Procure o RH.', 'Pessoal', 'Ativa', 'Opções Alterar Inativar'] }
    let(:uniform_row) { ['Tem uniforme?', 'No almoxarifado.', '-', 'Inativa', 'Opções Alterar Ativar'] }

    before { login_as(owner, scope: :user) }

    scenario 'lists the questions of the tenant from the menu' do
      visit root_path
      within('#sidebar') { click_on 'Perguntas frequentes' }

      expect(page).to have_current_path(copilot_faqs_path)
      expect(page).to have_css('h1.page-title', text: 'Perguntas frequentes do Copiloto')
      expect(Copilot::Faq.count).to eq(4)
      expect(html_table_to_rows).to eq([header, receipt_row, vacation_row, uniform_row])
      expect(page).to have_css('.counter-card', text: "Total de perguntas\n3")
      expect(page).to have_css('.counter-card', text: "Perguntas ativas\n2")
      expect(page).to have_css('.counter-card', text: "Perguntas inativas\n1")
      expect(page).to have_no_text('Pergunta de outra empresa?')
      expect(page).to have_no_css('option', text: 'Alheia')
    end

    scenario 'sorts by question and by category' do
      expect(Copilot::Faq.count).to eq(4)

      visit copilot_faqs_path(sort: 'question', direction: 'desc')

      expect(html_table_to_rows).to eq([header, uniform_row, vacation_row, receipt_row])

      visit copilot_faqs_path(sort: 'category', direction: 'desc')

      expect(html_table_to_rows).to eq([header, vacation_row, receipt_row, uniform_row])
    end

    scenario 'filters by each field' do
      expect(Copilot::Faq.count).to eq(4)

      { { text: 'ferias' } => [vacation_row], { text: 'almoxarifado' } => [uniform_row], { category: 'Documentos' } => [receipt_row],
        { status: 'deactivated' } => [uniform_row] }.each do |filters, rows|
        visit copilot_faqs_path(filters)

        expect(html_table_to_rows).to eq([header, *rows])
      end
    end

    scenario 'keeps the counters of both statuses when filtering by status' do
      visit copilot_faqs_path(status: 'active')

      expect(Copilot::Faq.count).to eq(4)
      expect(html_table_to_rows).to eq([header, receipt_row, vacation_row])
      expect(page).to have_css('.counter-card', text: "Perguntas inativas\n1")
    end

    scenario 'edits a question' do
      visit copilot_faqs_path
      within("#copilot_faq_#{vacation.id}") { first(:link, 'Alterar').click }

      expect(page).to have_field('Pergunta', with: 'Quando tiro férias?')

      fill_in 'Pergunta', with: 'Como peço férias?'
      fill_in 'Resposta', with: 'Fale com o RH até o dia 10.'
      fill_in 'Categoria', with: 'RH'

      expect { click_on 'Salvar Alterações' }.not_to change(Copilot::Faq, :count)

      expect(page).to have_current_path(copilot_faqs_path)
      expect(page).to have_text('Pergunta atualizada com sucesso.')
      expect(vacation.reload).to have_attributes(question: 'Como peço férias?', answer: 'Fale com o RH até o dia 10.', category: 'RH', tenant:)
      expect(vacation).to be_activated
    end

    scenario 'shows the errors of an invalid edition' do
      visit edit_copilot_faq_path(vacation)
      fill_in 'Resposta', with: ''
      click_on 'Salvar Alterações'

      expect(page.status_code).to eq(422)
      expect(page).to have_text('Resposta não pode ficar em branco')
      expect(vacation.reload.answer).to eq('Procure o RH.')
    end

    scenario 'does not reach a question of another tenant' do
      visit edit_copilot_faq_path(stranger)

      expect(page.status_code).to eq(404)
    end

    scenario 'does not update a question of another tenant' do
      page.driver.submit :patch, copilot_faq_path(stranger), { copilot_faq: { question: 'Invadida?' } }

      expect(page.status_code).to eq(404)
      expect(stranger.reload.question).to eq('Pergunta de outra empresa?')
    end

    scenario 'does not change the status of a question of another tenant' do
      page.driver.submit :patch, deactivate_copilot_faq_path(stranger), {}

      expect(page.status_code).to eq(404)
      expect(stranger.reload).to be_activated
    end

    scenario 'confirms before deactivating on a phone, without scrolling horizontally', :js do
      use_mobile_screen(width: 360)
      visit copilot_faqs_path

      expect(Copilot::Faq.count).to eq(4)
      expect(page).to have_text('Pessoal', count: 1)
      expect(page).to have_no_text('Procure o RH.')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      within("#copilot_faq_#{vacation.id}") { click_on 'Opções' }
      accept_confirm { find('.dropdown-menu.show').click_on('Inativar') }

      expect(page).to have_text('Registro inativado com sucesso.')
      expect(vacation.reload).not_to be_activated
    end

    scenario 'filters through the modal', :js do
      visit copilot_faqs_path
      find('[data-bs-target="#filtersModal"], [href="#filtersModal"]').click
      within_modal('#filtersModal') do
        select 'Pessoal', from: 'Categoria'
        click_on 'Aplicar'
      end

      expect(page).to have_no_text('Tem uniforme?')
      expect(Copilot::Faq.count).to eq(4)
      expect(html_table_to_rows).to eq([header.map(&:upcase), ['Quando tiro férias?', *vacation_row[1..-2], '']])
    end
  end

  context 'with a contact that asks the Copiloto', :app do
    let!(:contact) { create(:copilot_contact, tenant:) }
    let!(:vacation) { create(:copilot_faq, tenant:, question: 'Quando tiro férias?', answer: 'Procure o RH.') }

    before { login_as(owner, scope: :user) }

    def search_status
      Copilot::SearchFaqsCommand.call(contact, question: 'férias')[:status]
    end

    scenario 'takes a deactivated question out of the answers of the Copiloto' do
      expect(search_status).to eq(:ok)

      visit copilot_faqs_path
      page.driver.submit :patch, deactivate_copilot_faq_path(vacation), {}

      expect(page).to have_text('Registro inativado com sucesso.')
      expect(vacation.reload).not_to be_activated
      expect(search_status).to eq(:not_found)

      page.driver.submit :patch, activate_copilot_faq_path(vacation), {}

      expect(vacation.reload).to be_activated
      expect(search_status).to eq(:ok)
    end
  end

  context 'with more questions than a page', :app do
    let!(:faqs) { (10..20).map { |number| create(:copilot_faq, tenant:, question: "Dúvida #{number}", answer: 'Resposta', category: nil) } }
    let!(:other) { create(:copilot_faq, tenant:) }
    let(:rows) { faqs.reverse.map { |faq| [faq.question, 'Resposta', '-', 'Ativa', 'Opções Alterar Inativar'] } }

    before { login_as(owner, scope: :user) }

    scenario 'paginates keeping the filter and the sort' do
      visit copilot_faqs_path(text: 'duvida', sort: 'question', direction: 'desc')

      expect(Copilot::Faq.count).to eq(12)
      expect(html_table_to_rows).to eq([header, *rows.first(10)])

      within('.table-pagination') { click_on '2' }

      expect(html_table_to_rows).to eq([header, rows.last])
    end
  end

  context 'when creating a question', :app do
    let!(:registered) { create(:copilot_faq, tenant:) }

    before { login_as(owner, scope: :user) }

    scenario 'creates an active question' do
      visit copilot_faqs_path
      click_on 'Nova Pergunta'

      expect(page).to have_css('datalist option[value="Documentos"]', visible: :all)

      fill_in 'Pergunta', with: 'Onde abasteço?'
      fill_in 'Resposta', with: 'No posto conveniado.'
      fill_in 'Categoria', with: 'Frota'

      expect { click_on 'Cadastrar Pergunta' }.to change(Copilot::Faq, :count).by(1)

      expect(page).to have_current_path(copilot_faqs_path)
      expect(page).to have_text('Pergunta cadastrada com sucesso.')
      expect(Copilot::Faq.last).to have_attributes(tenant:, question: 'Onde abasteço?', answer: 'No posto conveniado.', category: 'Frota')
      expect(Copilot::Faq.last).to be_activated
    end

    scenario 'shows the errors of the required fields' do
      visit new_copilot_faq_path

      expect { click_on 'Cadastrar Pergunta' }.not_to change(Copilot::Faq, :count)

      expect(page.status_code).to eq(422)
      expect(page).to have_text('Pergunta não pode ficar em branco')
      expect(page).to have_text('Resposta não pode ficar em branco')
    end

    scenario 'creates an inactive question on a phone', :js do
      use_mobile_screen(width: 360)
      visit new_copilot_faq_path

      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      fill_in 'Pergunta', with: 'Onde abasteço?'
      fill_in 'Resposta', with: 'No posto conveniado.'
      uncheck 'Pergunta ativa'
      click_on 'Cadastrar Pergunta'

      expect(page).to have_text('Pergunta cadastrada com sucesso.')
      expect(Copilot::Faq.count).to eq(2)
      expect(Copilot::Faq.last).to have_attributes(tenant:, question: 'Onde abasteço?', answer: 'No posto conveniado.', category: nil,
                                                   activated?: false)
    end
  end

  context 'with a user that only reads', :app do
    let!(:reader) { create(:user, tenant:) }
    let!(:faq) { create(:copilot_faq, tenant:) }

    before do
      create(:access, user: reader, resource: app_resource)
      create(:access, user: reader, resource: faqs_resource)
      login_as(reader, scope: :user)
    end

    scenario 'sees the listing without the actions' do
      visit copilot_faqs_path

      expect(Copilot::Faq.count).to eq(1)
      expect(page).to have_no_link('Nova Pergunta')
      expect(html_table_to_rows).to eq(
        [header, ['Onde envio o comprovante de entrega? Documentos', 'Entregue o comprovante no administrativo.', 'Documentos', 'Ativa', '']],
      )
    end

    scenario 'cannot change a question' do
      attributes = { copilot_faq: { question: 'Invadida?', answer: 'Sim' } }

      expect { page.driver.submit :post, copilot_faqs_path, attributes }.not_to change(Copilot::Faq, :count)

      page.driver.submit :patch, copilot_faq_path(faq), attributes
      page.driver.submit :patch, deactivate_copilot_faq_path(faq), {}

      expect(faq.reload).to have_attributes(question: 'Onde envio o comprovante de entrega?', activated?: true)
    end
  end

  context 'with a user without access', :app do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      create(:copilot_faq, tenant:)
      login_as(operator, scope: :user)
    end

    scenario 'does not show the questions' do
      visit copilot_faqs_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_text('Onde envio o comprovante de entrega?')
    end
  end

  context 'when out of the app host' do
    before { login_as(owner, scope: :user) }

    scenario 'does not exist' do
      visit copilot_faqs_path

      expect(page.status_code).to eq(404)
    end
  end
end
