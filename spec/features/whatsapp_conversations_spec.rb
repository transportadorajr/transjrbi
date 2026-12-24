require 'rails_helper'

describe 'WhatsApp conversations' do
  let(:modal) { '#whatsapp_conversations_modal' }
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:operator) { create(:user, tenant:, user_type: :operator) }
  let!(:conversations_resource) { create(:resource, slug: 'whatsapp_conversations', name: 'Conversas do WhatsApp', writable: false) }

  def frame_headers(id)
    page.driver.header('Turbo-Frame', id)
  end

  def items
    all('.chat-item').map { |item| item.text.squish }
  end

  def visit_list(**)
    frame_headers('whatsapp_conversations_list')
    visit whatsapp_conversations_path(**)
  end

  def visit_thread(message, **)
    frame_headers('whatsapp_conversation_thread')
    visit whatsapp_conversation_path(message, **)
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen' do
      visit whatsapp_conversations_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'with a user without permission' do
    let!(:message) { create(:whatsapp_message, tenant:, body: 'Texto privado') }

    before { login_as(operator, scope: :user) }

    scenario 'hides the button and refuses the conversations' do
      visit root_path
      expect(page).to have_css('.main-navbar')
      expect(page).to have_no_css('#whatsapp_conversations_button')

      visit_list
      expect(page).to have_no_text('Texto privado')
      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')

      visit_thread(message)
      expect(page).to have_no_text('Texto privado')
    end
  end

  context 'with a permitted operator' do
    let!(:access) { create(:access, user: operator, resource: conversations_resource) }
    let!(:message) { create(:whatsapp_message, tenant:) }

    before { login_as(operator, scope: :user) }

    scenario 'offers the button on the logistics host' do
      visit root_path

      expect(page).to have_css('#whatsapp_conversations_button')
    end

    scenario 'answers only the frames of the modal' do
      visit whatsapp_conversations_path

      expect(page).to have_current_path(root_path)
    end

    scenario 'never lets the browser store the conversations' do
      visit_thread(message)

      expect(page.response_headers['Cache-Control']).to include('no-store')
    end
  end

  context 'with an operator of the maintenance', :maintenance, flipper: :maintenance do
    let!(:maintenance_resource) { create(:resource, slug: 'maintenance', writable: false) }

    before do
      create(:whatsapp_message, tenant:, sender_name: 'Maria')
      create(:access, user: operator, resource: maintenance_resource)
      create(:access, user: operator, resource: conversations_resource)
      login_as(operator, scope: :user)
    end

    scenario 'shows the conversations on the maintenance host' do
      visit root_path
      expect(page).to have_css('#whatsapp_conversations_button')

      visit_list
      expect(items.size).to eq(1)
    end
  end

  context 'on the app host', :app do
    let!(:app_resource) { create(:resource, slug: 'app', writable: false) }

    before { login_as(owner, scope: :user) }

    scenario 'offers the button' do
      visit root_path

      expect(page).to have_css('#whatsapp_conversations_button')
    end
  end

  context 'on the HR host', :hr, flipper: :hr do
    let!(:hr_resource) { create(:resource, slug: 'hr', writable: false) }

    before { login_as(owner, scope: :user) }

    scenario 'has neither the button nor the screen' do
      visit root_path
      expect(page).to have_css('.main-navbar')
      expect(page).to have_no_css('#whatsapp_conversations_button')

      visit whatsapp_conversations_path
      expect(page.status_code).to eq(404)
    end
  end

  context 'without messages' do
    before { login_as(owner, scope: :user) }

    scenario 'shows the empty state' do
      visit_list

      expect(Whatsapp::Message.count).to eq(0)
      expect(page).to have_text('Nenhuma conversa do WhatsApp encontrada.')
    end
  end

  context 'with more conversations than a page' do
    let!(:messages) do
      Array.new(11) { |number| create(:whatsapp_message, tenant:, phone: "55119000000#{number + 10}", sender_name: "Pessoa #{number}") }
    end
    let!(:maria) { create(:whatsapp_message, tenant:, phone: '5511977776666', sender_name: 'Maria') }

    before { login_as(owner, scope: :user) }

    scenario 'pages the conversations keeping the filters' do
      visit_list(search: 'pessoa')
      expect(Whatsapp::Message.count).to eq(messages.size + 1)
      expect(items.size).to eq(10)

      click_on 'Próxima'
      expect(items).to contain_exactly(start_with('Pessoa'))
    end
  end

  context 'with conversations' do
    let!(:contact) { create(:copilot_contact, :driver, tenant:, name: 'Antonio Ramos', phone: '11988887777') }
    let!(:question) do
      create(:whatsapp_message, tenant:, phone: '551188887777', sender_name: 'Toninho', body: 'Onde está a carga?', sent_at: Time.zone.local(2026, 12, 16, 9))
    end
    let!(:reply) do
      create(:whatsapp_message, :sent, tenant:, phone: '5511988887777', body: 'Em Ipatinga.', sent_at: Time.zone.local(2026, 12, 16, 9, 1))
    end
    let!(:failed) do
      create(:whatsapp_message, :sent, tenant:, phone: '5511988887777', body: 'Mais alguma dúvida?', status_type: 'failed', error_message: 'HTTP 400',
                                       sent_at: Time.zone.local(2026, 12, 17, 8))
    end
    let!(:maria) { create(:whatsapp_message, tenant:, phone: '5511977776666', sender_name: 'Maria', body: 'Bom dia', sent_at: Time.zone.local(2026, 12, 17, 9)) }
    let!(:stranger) { create(:whatsapp_message, phone: '5511955554444', sender_name: 'Outra empresa', body: 'Segredo') }

    before do
      travel_to Time.zone.local(2026, 12, 17, 10)
      create(:copilot_message, conversation: create(:copilot_conversation, contact:), whatsapp_message: question,
                               tools_used: [{ name: 'ordens_e_infos', status: 'ok', arguments: {} }])
      login_as(owner, scope: :user)
    end

    scenario 'lists the conversations of the tenant only' do
      visit_list

      expect(Whatsapp::Message.count).to eq(5)
      expect(items).to eq(['Maria 09:00 Bom dia', 'Antonio Ramos 08:00 Falhou Mais alguma dúvida? Conversa com erro'])
    end

    scenario 'filters the conversations' do
      visit_list(search: 'antonio')
      expect(items).to contain_exactly(start_with('Antonio Ramos'))

      visit_list(with_error: '1')
      expect(items).to contain_exactly(start_with('Antonio Ramos'))

      visit_list(start_date: '2026-12-17', end_date: '2026-12-17', search: '97777')
      expect(items).to contain_exactly(start_with('Maria'))

      visit_list(start_date: '2026-12-17', end_date: '2026-12-01')
      expect(items).to be_empty
      expect(page).to have_text('Mensagens até não pode ser anterior à data inicial')
    end

    scenario 'shows the messages with their status, lookups and errors' do
      visit_thread(question)

      expect(find('.chat-header').text.squish).to eq('Antonio Ramos (11) 98888-7777 · Motorista')
      expect(all('.chat-day').map(&:text)).to eq(%w[Ontem Hoje])
      expect(all('.chat-bubble').map { |bubble| bubble.text.squish }).to eq(
        ['Onde está a carga? Copiloto consultou Viagens e ordens: encontrou 09:00', 'Em Ipatinga. 09:01 Enviada',
         'Mais alguma dúvida? Não enviada: HTTP 400 08:00 Falhou'],
      )
      expect(page).to have_no_field
    end

    scenario 'does not open a conversation of another tenant' do
      visit_thread(stranger)

      expect(page.status_code).to eq(404)
    end

    scenario 'reads the conversations in the modal', :js do
      visit root_path
      find_by_id('whatsapp_conversations_button').click

      within(modal) do
        expect(page).to have_text('Selecione uma conversa')
        click_on 'Antonio Ramos'
        expect(page).to have_css('.chat-bubble', count: 3)
        expect(page).to have_css('.chat-item.active', text: 'Antonio Ramos')
        expect(page).to have_css('.chat-item', text: 'Maria')

        fill_in 'Buscar por nome ou telefone', with: "maria\n"
        expect(page).to have_no_css('.chat-item', text: 'Antonio Ramos')
        expect(page).to have_css('.chat-item', text: 'Maria')

        find('button[aria-label="Filtros"]').click
        click_on 'Limpar Filtros'
        expect(page).to have_css('.chat-item', count: 2)

        find('.btn-close').click
      end

      expect(page).to have_no_css('.whatsapp-conversations', visible: :all)
    end

    scenario 'loads the earlier messages', :js do
      stub_const('Whatsapp::Conversation::MESSAGES_LIMIT', 2)
      visit root_path
      find_by_id('whatsapp_conversations_button').click

      within(modal) do
        click_on 'Antonio Ramos'
        expect(page).to have_css('.chat-bubble', count: 2)
        expect(page).to have_no_text('Onde está a carga?')

        click_on 'Carregar anteriores'
        expect(page).to have_css('.chat-bubble', count: 3)
        expect(page).to have_no_link('Carregar anteriores')
      end
    end

    scenario 'shows one side at a time on a phone', :js do
      use_mobile_screen(width: 360)
      visit root_path
      find_by_id('whatsapp_conversations_button').click

      within(modal) do
        expect(page).to have_no_text('Selecione uma conversa')
        click_on 'Antonio Ramos'
        expect(page).to have_css('.chat-bubble', count: 3)
        expect(page).to have_no_css('.chat-item')

        find('button[aria-label="Voltar para as conversas"]').click
        expect(page).to have_css('.chat-item', count: 2)
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
