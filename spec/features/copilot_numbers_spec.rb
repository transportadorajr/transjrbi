require 'rails_helper'

describe 'WhatsApp numbers' do
  let(:header) { ['Setor', 'Quem responde', 'Situação', 'Situação desde', 'Ações'] }
  let(:api_url) { 'https://whatsapp.example.test' }
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:app_resource) { create(:resource, slug: 'app', writable: false) }
  let!(:connection_resource) { create(:resource, slug: 'copilot_connection', name: 'Conexão do Copiloto') }

  context 'without a signed in user', :app do
    scenario 'redirects to the login screen' do
      visit copilot_numbers_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'without the Evolution API configured', :app do
    before { login_as(owner, scope: :user) }

    scenario 'tells that the access is missing and offers no new number' do
      visit root_path
      within('#sidebar') { click_on 'Números do WhatsApp' }

      expect(page).to have_current_path(copilot_numbers_path)
      expect(page).to have_text('Não configurada')
      expect(page).to have_text('Nenhum registro encontrado')
      expect(page).to have_no_link('Novo Número')
      expect(Evolution::Instance.count).to eq(0)
    end
  end

  context 'with numbers', :app do
    let!(:default_instance) do
      create(:evolution_instance, tenant:, connection_status_type: :open, connection_changed_at: Time.zone.local(2026, 12, 20, 8))
    end
    let!(:team_instance) { create(:evolution_instance, :team, tenant:, connection_status_type: :connecting, connection_lost_at: Time.current) }
    let!(:copilot_instance) { create(:evolution_instance, :team, tenant:, name: 'Motoristas', instance_name: 'motoristas', mode_type: :copilot) }
    let!(:inactive_instance) { create(:evolution_instance, :team, tenant:, name: 'Vendas', instance_name: 'vendas', activated_at: nil) }
    let!(:stranger) { create(:evolution_instance, name: 'Outra empresa') }

    let(:default_row) { ['Copiloto JR Padrão Copiloto', 'Copiloto', 'Conectado', '20/12/2026 08:00', 'Opções Conexão Alterar'] }
    let(:team_row) { ['Financeiro Só equipe', 'Só equipe', 'Reconectando', '-', 'Opções Conexão Alterar Desativar'] }
    let(:copilot_row) { ['Motoristas Copiloto', 'Copiloto', 'Desconectado', '-', 'Opções Conexão Alterar Tornar padrão Desativar'] }
    let(:inactive_row) { ['Vendas Só equipe', 'Só equipe', 'Inativo', '-', 'Opções Alterar Ativar'] }

    before { login_as(owner, scope: :user) }

    scenario 'lists the numbers of the tenant with the sector, the mode and the situation' do
      visit copilot_numbers_path

      expect(Evolution::Instance.count).to eq(5)
      expect(html_table_to_rows).to eq([header, default_row, team_row, copilot_row, inactive_row])
      expect(page).to have_css('.counter-card', text: "Total de números\n4")
      expect(page).to have_css('.counter-card', text: "Números ativos\n3")
      expect(page).to have_css('.counter-card', text: "Números inativos\n1")
      expect(WebMock).not_to have_requested(:any, /whatsapp\.example\.test/)
    end

    scenario 'filters and sorts the list' do
      expect(Evolution::Instance.count).to eq(5)

      { { name: 'motor' } => [copilot_row], { mode_type: 'team' } => [team_row, inactive_row], { status: 'deactivated' } => [inactive_row],
        { sort: 'name', direction: 'desc' } => [inactive_row, copilot_row, team_row, default_row] }.each do |filters, rows|
        visit copilot_numbers_path(filters)

        expect(html_table_to_rows).to eq([header, *rows])
      end
    end

    scenario 'paginates the list' do
      allow(Kaminari.config).to receive(:default_per_page).and_return(3)
      visit copilot_numbers_path(page: 2)

      expect(Evolution::Instance.count).to eq(5)
      expect(html_table_to_rows).to eq([header, inactive_row])
    end

    scenario 'registers a number answered only by the team' do
      visit copilot_numbers_path
      click_on 'Novo Número'
      fill_in 'Setor', with: 'Recursos Humanos'

      expect { click_on 'Cadastrar Número' }.to change(Evolution::Instance, :count).by(1)

      expect(page).to have_current_path(copilot_numbers_path)
      expect(page).to have_text('Número cadastrado com sucesso.')
      expect(Evolution::Instance.last).to have_attributes(tenant:, name: 'Recursos Humanos', instance_name: 'recursos-humanos', mode_type: 'team', default?: false)
    end

    scenario 'shows the errors of an incomplete number' do
      visit new_copilot_number_path

      expect { click_on 'Cadastrar Número' }.not_to change(Evolution::Instance, :count)

      expect(page.status_code).to eq(422)
      expect(page).to have_text('Setor não pode ficar em branco')
    end

    scenario 'edits a number without showing its token' do
      visit edit_copilot_number_path(team_instance)

      expect(page).to have_field('Nome da instância', with: 'financeiro')
      expect(find_field('Token da instância').value).to be_blank
      expect(page.body).not_to include('team-token')

      fill_in 'Setor', with: 'Fiscal'
      select 'Copiloto', from: 'Quem responde'

      expect { click_on 'Salvar Alterações' }.not_to change(Evolution::Instance, :count)
      expect(page).to have_text('Número atualizado com sucesso.')
      expect(team_instance.reload).to have_attributes(name: 'Fiscal', mode_type: 'copilot', instance_name: 'financeiro', instance_token: 'team-token')
    end

    scenario 'keeps the default number answered by the Copiloto' do
      visit edit_copilot_number_path(default_instance)
      select 'Só equipe', from: 'Quem responde'
      click_on 'Salvar Alterações'

      expect(page.status_code).to eq(422)
      expect(page).to have_text('Antes, escolha outro número padrão.')
      expect(default_instance.reload).to be_mode_copilot
    end

    scenario 'refuses to deactivate the default number by a forged request' do
      page.driver.submit :patch, deactivate_copilot_number_path(default_instance), {}

      expect(page).to have_text('O número padrão não pode ser desativado. Antes, escolha outro número padrão.')
      expect(default_instance.reload).to be_activated
      expect(WebMock).not_to have_requested(:any, /whatsapp\.example\.test/)
    end

    scenario 'chooses another default number, which frees the previous one' do
      page.driver.submit :patch, make_default_copilot_number_path(copilot_instance), {}

      expect(page).to have_text('Número padrão alterado com sucesso.')
      expect(tenant.evolution_instances.default).to contain_exactly(copilot_instance)
      within("#evolution_instance_#{default_instance.id}") { expect(page).to have_link('Desativar') }

      page.driver.submit :patch, make_default_copilot_number_path(team_instance), {}

      expect(page).to have_text('Só um número ativo no modo Copiloto pode ser o padrão.')
    end

    scenario 'deactivates a number on a phone, ending its session, and activates it again', :js do
      logout = stub_request(:delete, "#{api_url}/instance/logout/motoristas").to_return(body: { status: 'SUCCESS' }.to_json)
      use_mobile_screen(width: 360)
      visit copilot_numbers_path

      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      within("#evolution_instance_#{copilot_instance.id}") { click_on 'Opções' }
      accept_confirm(/Deseja desativar o número Motoristas\?/) { click_on 'Desativar' }

      expect(page).to have_text('Número desativado com sucesso.')
      expect(copilot_instance.reload).not_to be_activated
      expect(default_instance.reload).to be_connection_open
      expect(logout).to have_been_requested.once

      within("#evolution_instance_#{copilot_instance.id}") { click_on 'Opções' }
      accept_confirm(/Deseja ativar o número Motoristas\?/) { click_on 'Ativar' }

      expect(page).to have_text('Número ativado com sucesso.')
      expect(copilot_instance.reload).to be_activated
    end

    scenario 'keeps the number active when its session cannot be ended' do
      stub_request(:delete, "#{api_url}/instance/logout/financeiro").to_return(status: 503)
      page.driver.submit :patch, deactivate_copilot_number_path(team_instance), {}

      expect(page).to have_text('Não foi possível encerrar a sessão do número, que continua ativo.')
      expect(team_instance.reload).to be_activated
    end

    scenario 'connects and disconnects a number without touching the default one' do
      logout = stub_request(:delete, "#{api_url}/instance/logout/financeiro").to_return(body: { status: 'SUCCESS' }.to_json)
      page.driver.submit :delete, copilot_number_connection_path(team_instance), {}

      expect(page).to have_text('Número desconectado com sucesso.')
      expect(page).to have_css('h1.page-title', text: 'Conexão: Financeiro')
      expect(team_instance.reload).to be_connection_closed
      expect(default_instance.reload).to be_connection_open
      expect(logout).to have_been_requested.once
    end

    scenario 'reaches neither the number of another tenant nor the connection of an inactive one' do
      [edit_copilot_number_path(stranger), copilot_number_connection_path(stranger), copilot_number_connection_status_path(stranger),
       copilot_number_connection_path(inactive_instance), copilot_number_connection_status_path(inactive_instance)].each do |path|
        login_as(owner, scope: :user)
        visit path

        expect(page.status_code).to eq(404)
      end
    end

    scenario 'opens the list from the previous address of the connection screen' do
      visit '/copilot/connection'

      expect(page).to have_current_path(copilot_numbers_path)
    end
  end

  context 'when an operator can only read', :app do
    let!(:instance) { create(:evolution_instance, :team, tenant:) }
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: app_resource)
      create(:access, user: operator, resource: connection_resource, reads: true, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'sees the list without changing anything' do
      visit copilot_numbers_path

      expect(Evolution::Instance.count).to eq(1)
      expect(html_table_to_rows).to eq([header, ['Financeiro Só equipe', 'Só equipe', 'Desconectado', '-', '']])
      expect(page).to have_no_link('Novo Número')

      [[:post, copilot_numbers_path], [:patch, copilot_number_path(instance)], [:patch, deactivate_copilot_number_path(instance)],
       [:patch, activate_copilot_number_path(instance)], [:patch, make_default_copilot_number_path(instance)]].each do |verb, path|
        page.driver.submit verb, path, { evolution_instance: { name: 'Forjado' } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
      expect(instance.reload).to have_attributes(name: 'Financeiro', activated?: true)
    end
  end

  context 'when the owner opens it on the logistics host' do
    before { login_as(owner, scope: :user) }

    scenario 'answers not found' do
      visit copilot_numbers_path

      expect(page.status_code).to eq(404)
    end
  end
end
