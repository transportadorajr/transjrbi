require 'rails_helper'

describe 'Copiloto metrics' do
  let(:header) { ['Dúvida', 'Vezes', 'Sem resposta'] }
  let(:ferias_row) { ['Férias 1 sem resposta', '2', '1'] }
  let(:comprovante_row) { ['comprovante Nenhuma sem resposta', '1', '0'] }
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:metrics_resource) { create(:resource, slug: 'copilot_metrics', name: 'Métricas do Copiloto', writable: false) }
  let!(:integrations_resource) { create(:resource, slug: 'integrations', name: 'Integrações') }

  before { travel_to Time.zone.local(2026, 12, 17, 10) }

  def cards
    all('.counter-card').map { |card| card.text.squish }
  end

  def faq(question, status = 'ok')
    { name: 'duvidas_frequentes', status:, arguments: { question: } }
  end

  context 'without a signed in user', :app do
    scenario 'redirects to the login screen' do
      visit copilot_metrics_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'without messages', :app do
    before { login_as(owner, scope: :user) }

    scenario 'opens from the menu with the empty state' do
      visit root_path
      within('#sidebar') { click_on 'Métricas' }

      expect(page).to have_current_path(copilot_metrics_path)
      expect(page).to have_css('h1.page-title', text: 'Métricas do Copiloto')
      expect(page).to have_text('Mensagens de 01/12/2026 a 31/12/2026')
      expect(Copilot::Message.count).to eq(0)
      expect(cards).to eq(['Mensagens 0', 'Não encontrei -', 'Com erro 0', 'Tokens 0'])
      expect(page).to have_text('Nenhum registro encontrado', count: 2)
    end
  end

  context 'with messages', :app do
    let!(:contact) { create(:copilot_contact, tenant:, name: 'Antonio Ramos') }
    let!(:conversation) { create(:copilot_conversation, contact:) }

    before do
      december = Time.zone.local(2026, 12, 10, 9)
      create(:copilot_message, conversation:, created_at: december, tools_used: [faq('Férias')], input_tokens: 1_000_000, output_tokens: 100_000)
      create(:copilot_message, conversation:, created_at: december, tools_used: [faq('ferias', 'not_found')], error_message: 'Falhou')
      create(:copilot_message, conversation:, created_at: Time.zone.local(2026, 11, 10, 9), tools_used: [faq('comprovante')], input_tokens: 10)
      create(:copilot_message, created_at: december, tools_used: [faq('segredo de outra empresa')], input_tokens: 999)
      login_as(owner, scope: :user)
    end

    scenario 'shows the usage of the month of the tenant only' do
      visit copilot_metrics_path

      expect(Copilot::Message.count).to eq(4)
      expect(cards).to eq(['Mensagens 2', 'Não encontrei 50,0%', 'Com erro 1', 'Tokens 1.100.000'])
      expect(html_table_to_rows).to eq([header, ferias_row])
      expect(page).to have_no_text('segredo de outra empresa')
      expect(page).to have_no_text('Antonio Ramos')
      expect(page).to have_link('Informar os preços', href: edit_integrations_open_ai_account_path)
    end

    context 'with the token prices set' do
      let!(:account) { create(:open_ai_account, tenant:, input_token_price_cents: 25, output_token_price_cents: 200) }

      scenario 'shows the estimated cost' do
        visit copilot_metrics_path

        expect(account).to be_token_prices
        expect(cards.last).to eq('Custo estimado US$ 0,45')
        expect(page).to have_text('O custo usa os preços atuais da integração com a OpenAI')
        expect(page).to have_no_link('Informar os preços')
      end
    end

    context 'with another question in the month' do
      let!(:message) { create(:copilot_message, conversation:, created_at: Time.zone.local(2026, 12, 11, 9), tools_used: [faq('comprovante')]) }

      scenario 'sorts the questions and keeps the sort while filtering' do
        visit copilot_metrics_path
        expect(message.tenant.copilot_messages.count).to eq(4)
        expect(html_table_to_rows).to eq([header, ferias_row, comprovante_row])

        within('#copilot_metrics_questions') { click_on 'Dúvida' }
        expect(html_table_to_rows).to eq([header, comprovante_row, ferias_row])

        within('#copilot_metrics_questions') { click_on 'Dúvida' }
        expect(html_table_to_rows).to eq([header, ferias_row, comprovante_row])

        within('#copilot_metrics_questions') { click_on 'Vezes' }
        within('#copilot_metrics_questions') { click_on 'Vezes' }
        within('#filtersModal') { click_on 'Aplicar' }
        expect(html_table_to_rows).to eq([header, comprovante_row, ferias_row])

        click_on 'Mês'
        expect(html_table_to_rows).to eq([header, comprovante_row, ferias_row])
      end
    end

    scenario 'filters by period' do
      visit copilot_metrics_path
      click_on 'Mês passado'

      expect(page).to have_text('Mensagens de 01/11/2026 a 30/11/2026')
      expect(html_table_to_rows).to eq([header, comprovante_row])

      within('#filtersModal') do
        fill_in 'Mensagens a partir de', with: '2026-12-01'
        fill_in 'Mensagens até', with: '2026-12-10'
        click_on 'Aplicar'
      end

      expect(html_table_to_rows).to eq([header, ferias_row])
    end

    scenario 'refuses a period longer than 12 months' do
      visit copilot_metrics_path(start_date: '2025-01-01', end_date: '2026-12-31')

      expect(page).to have_current_path(copilot_metrics_path)
      expect(page).to have_text('Mensagens até deve ficar a no máximo 12 meses da data inicial')
    end

    scenario 'draws the charts on a phone without scrolling horizontally', :js do
      use_mobile_screen(width: 360)
      visit copilot_metrics_path(start_date: '2026-12-01', end_date: '2026-12-31')

      expect(page).to have_css('#copilot_metrics_daily canvas')
      expect(page).to have_css('#copilot_metrics_subjects canvas')
      expect(page).to have_no_css('th', text: /sem resposta/i)
      expect(page).to have_css('#copilot_metrics_questions td', text: '1 sem resposta')
      expect(page).to have_link('Ordenar por')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'with more questions than a page', :app do
    let!(:conversation) { create(:copilot_conversation, contact: create(:copilot_contact, tenant:)) }

    before do
      tools_used = Array.new(Kaminari.config.default_per_page + 1) { |index| faq("duvida #{format('%03d', index)}") }
      create(:copilot_message, conversation:, tools_used:)
      login_as(owner, scope: :user)
    end

    scenario 'keeps the period while paging' do
      visit copilot_metrics_path(start_date: '2026-12-10', end_date: '2026-12-20')
      expect(Copilot::Message.count).to eq(1)

      within('.table-pagination') { click_on '2' }

      expect(html_table_to_rows).to eq([header, ["duvida #{format('%03d', Kaminari.config.default_per_page)} Nenhuma sem resposta", '1', '0']])
      expect(page).to have_text('Mensagens de 10/12/2026 a 20/12/2026')
    end
  end

  context 'with a user that only reads the metrics', :app do
    let!(:reader) { create(:user, tenant:) }

    before do
      create(:access, user: reader, resource: app_resource)
      create(:access, user: reader, resource: metrics_resource)
      login_as(reader, scope: :user)
    end

    scenario 'sees the metrics without the link to the prices' do
      visit copilot_metrics_path

      expect(page).to have_css('h1.page-title', text: 'Métricas do Copiloto')
      expect(page).to have_no_link('Informar os preços')
    end
  end

  context 'with a user without access', :app do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      login_as(operator, scope: :user)
    end

    scenario 'does not show the metrics' do
      visit copilot_metrics_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end
  end

  context 'when out of the app host' do
    before { login_as(owner, scope: :user) }

    scenario 'does not exist' do
      visit copilot_metrics_path

      expect(page.status_code).to eq(404)
    end
  end
end
