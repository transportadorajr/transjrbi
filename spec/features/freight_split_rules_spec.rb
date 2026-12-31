require 'rails_helper'

describe 'Freight split rules' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Regras de rateio', slug: 'freight_split_rules') }
  let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']) }

  context 'without a signed in user' do
    scenario 'redirects the listing to the login screen' do
      visit freight_split_rules_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no rules' do
      scenario 'shows the empty state message' do
        visit freight_split_rules_path

        expect(FreightSplitRule.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when there are rules' do
      let!(:ferrosider) { create(:freight_split_rule, tenant:, customer_group: usiminas) }
      let!(:readjusted) { create(:freight_split_rule, tenant:, customer_group: usiminas, rate_cents: 55_000, valid_month: Date.new(2027, 1, 1)) }
      let!(:paraguay) do
        create(:freight_split_rule, tenant:, customer_group: usiminas, name: 'Usiminas x Paraguai', recipient_terms: %w[FERROPAR],
                                    rate_target_type: 'fleet', activated_at: nil)
      end
      let!(:stranger_rule) do
        create(:freight_split_rule, tenant: other_tenant, customer_group: create(:customer_group, tenant: other_tenant), name: 'RATEIO DE OUTRA')
      end

      scenario 'lists the rules of the tenant from the registrations menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Cadastros'
          click_on 'Regras de rateio'
        end

        expect(page).to have_current_path(freight_split_rules_path)
        expect(FreightSplitRule.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Grupo do pagador', 'Origem', 'Vigência', 'Valor por tonelada', 'Valor por tonelada vai para',
             'Placa internacional', 'Status', 'Ações'],
            ['Usiminas x Ferrosider', 'USIMINAS', 'Ipatinga/MG', '01/2027', 'R$ 550,00', 'Exportação', 'INT6R01', 'Ativo',
             'Opções Visualizar Alterar Inativar Excluir'],
            ['Usiminas x Ferrosider', 'USIMINAS', 'Ipatinga/MG', '12/2026', 'R$ 500,00', 'Exportação', 'INT6R01', 'Ativo',
             'Opções Visualizar Alterar Inativar Excluir'],
            ['Usiminas x Paraguai', 'USIMINAS', 'Ipatinga/MG', '12/2026', 'R$ 500,00', 'Frota', 'INT6R01', 'Inativo',
             'Opções Visualizar Alterar Ativar Excluir'],
          ],
        )
        expect(page).to have_css('.counter-card', text: "Total de rateios\n3")
        expect(page).to have_css('.counter-card', text: "Rateios ativos\n2")
        expect(page).to have_css('.counter-card', text: "Rateios inativos\n1")
        expect(page).to have_link('Novo Rateio', href: new_freight_split_rule_path)
        expect(page).to have_no_text('RATEIO DE OUTRA')
      end

      scenario 'filters the rules by name, group and status' do
        visit freight_split_rules_path
        fill_in 'Nome do rateio', with: 'parag'
        select 'USIMINAS', from: 'Grupo do pagador'
        select 'Inativo', from: 'Status'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Grupo do pagador', 'Origem', 'Vigência', 'Valor por tonelada', 'Valor por tonelada vai para',
             'Placa internacional', 'Status', 'Ações'],
            ['Usiminas x Paraguai', 'USIMINAS', 'Ipatinga/MG', '12/2026', 'R$ 500,00', 'Frota', 'INT6R01', 'Inativo',
             'Opções Visualizar Alterar Ativar Excluir'],
          ],
        )
      end

      context 'when the rule has split CT-es' do
        before do
          create(:freight_split, tenant:, freight_split_rule: ferrosider, fleet_amount_cents: 1_500_000, international_amount_cents: 1_800_000)
          create(:freight_split, tenant:, freight_split_rule: ferrosider, fleet_amount_cents: 1_436_650, international_amount_cents: 1_563_350)
        end

        scenario 'shows the rule with the split totals' do
          visit freight_split_rule_path(ferrosider)

          expect(page).to have_css('h1.page-title', text: 'Usiminas x Ferrosider')
          expect(dl_to_hash('#freight_split_rule_data')).to eq(
            'Nome' => 'Usiminas x Ferrosider',
            'Grupo do pagador' => 'USIMINAS',
            'Origem' => 'Ipatinga/MG',
            'Destinatários' => 'FERROSIDER',
            'Vigência' => '12/2026',
            'Valor por tonelada' => 'R$ 500,00',
            'Valor por tonelada vai para' => 'Exportação',
            'Placa internacional' => 'INT6R01 · JECI FERREIRA DE SOUZA JUNIOR',
            'Status' => 'Ativo',
            'CT-es rateados' => '2',
            'Total da frota' => 'R$ 29.366,50',
            'Total internacional' => 'R$ 33.633,50',
          )
        end
      end

      scenario 'does not show a rule of another tenant' do
        visit freight_split_rule_path(stranger_rule)

        expect(page.status_code).to eq(404)
      end

      scenario 'deactivates an active rule from the listing' do
        visit freight_split_rules_path
        page.driver.submit :patch, deactivate_freight_split_rule_path(ferrosider), {}

        expect(page).to have_text('inativado com sucesso')
        expect(ferrosider.reload).not_to be_activated
      end
    end

    context 'when creating a rule' do
      let!(:international_trip) do
        create(:atua_transport_document, tenant:, number: '4401', document_kind: 'ce', plate: 'INT6R00', driver_code: 3,
                                         driver_name: 'JECI FERREIRA DE SOUZA JUNIOR')
      end

      scenario 'creates an active rule and recalculates the splits' do
        visit freight_split_rules_path
        click_on 'Novo Rateio'
        fill_in 'Nome', with: 'Usiminas x Ferrosider'
        select 'USIMINAS', from: 'Grupo do pagador'
        fill_in 'Cidade de origem', with: 'Ipatinga'
        fill_in 'UF de origem', with: 'mg'
        fill_in 'Destinatários', with: 'FERROSIDER'
        fill_in 'Vigência', with: '2026-12'
        fill_in 'Valor por tonelada', with: '500,00'
        fill_in 'Placa internacional', with: 'INT6R01'
        fill_in 'Motorista internacional', with: 'JECI FERREIRA DE SOUZA JUNIOR'

        expect { click_on 'Cadastrar Rateio' }.to change(FreightSplitRule, :count).by(1)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        rule = FreightSplitRule.last
        expect(page).to have_current_path(freight_split_rule_path(rule))
        expect(page).to have_text('Rateio cadastrado com sucesso. Os CT-es serão rateados em segundo plano.')
        expect(rule).to have_attributes(tenant:, customer_group: usiminas, name: 'Usiminas x Ferrosider', origin_city: 'Ipatinga', origin_state: 'MG',
                                        recipient_terms: %w[FERROSIDER], valid_month: Date.new(2026, 12, 1), rate_cents: 50_000,
                                        rate_target_type: 'international', international_plate: 'INT6R01', international_driver_code: 3,
                                        activated?: true)
      end

      scenario 'creates a rule whose rate per ton goes to the fleet' do
        visit new_freight_split_rule_path
        fill_in 'Nome', with: 'Usiminas Cubatão x Ferrosider'
        select 'USIMINAS', from: 'Grupo do pagador'
        fill_in 'Cidade de origem', with: 'Cubatão'
        fill_in 'UF de origem', with: 'SP'
        fill_in 'Destinatários', with: 'FERROSIDER'
        fill_in 'Vigência', with: '2026-12'
        fill_in 'Valor por tonelada', with: '420,00'
        select 'Frota', from: 'Valor por tonelada vai para'
        fill_in 'Placa internacional', with: 'INT6R01'
        fill_in 'Motorista internacional', with: 'JECI FERREIRA DE SOUZA JUNIOR'

        expect { click_on 'Cadastrar Rateio' }.to change(FreightSplitRule, :count).by(1)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(FreightSplitRule.last).to have_attributes(tenant:, customer_group: usiminas, name: 'Usiminas Cubatão x Ferrosider',
                                                         origin_city: 'Cubatão', origin_state: 'SP', recipient_terms: %w[FERROSIDER],
                                                         valid_month: Date.new(2026, 12, 1), rate_cents: 42_000, rate_target_type: 'fleet',
                                                         international_plate: 'INT6R01', international_driver_code: 3, activated?: true)
        expect(dl_to_hash('#freight_split_rule_data')).to eq(
          'Nome' => 'Usiminas Cubatão x Ferrosider',
          'Grupo do pagador' => 'USIMINAS',
          'Origem' => 'Cubatão/SP',
          'Destinatários' => 'FERROSIDER',
          'Vigência' => '12/2026',
          'Valor por tonelada' => 'R$ 420,00',
          'Valor por tonelada vai para' => 'Frota',
          'Placa internacional' => 'INT6R01 · JECI FERREIRA DE SOUZA JUNIOR',
          'Status' => 'Ativo',
          'CT-es rateados' => '0',
          'Total da frota' => 'R$ 0,00',
          'Total internacional' => 'R$ 0,00',
        )
      end

      scenario 'shows the errors of the required fields' do
        visit new_freight_split_rule_path

        expect { click_on 'Cadastrar Rateio' }.not_to change(FreightSplitRule, :count)

        expect(page).to have_text('Nome não pode ficar em branco')
        expect(page).to have_text('Destinatários não pode ficar em branco')
      end
    end

    context 'when editing a rule' do
      let!(:rule) { create(:freight_split_rule, tenant:, customer_group: usiminas) }

      scenario 'updates the rate and recalculates the splits' do
        visit freight_split_rule_path(rule)
        click_on 'Alterar'
        fill_in 'Valor por tonelada', with: '520,00'

        expect { click_on 'Salvar Alterações' }.to have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(page).to have_current_path(freight_split_rule_path(rule))
        expect(page).to have_text('Rateio atualizado com sucesso.')
        expect(rule.reload).to have_attributes(rate_cents: 52_000, rate_target_type: 'international')
      end

      scenario 'gives the rate per ton to the fleet' do
        visit edit_freight_split_rule_path(rule)
        select 'Frota', from: 'Valor por tonelada vai para'

        expect { click_on 'Salvar Alterações' }.to have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(rule.reload).to have_attributes(rate_cents: 50_000, rate_target_type: 'fleet')
      end
    end

    context 'when removing a rule' do
      let!(:rule) { create(:freight_split_rule, tenant:, customer_group: usiminas) }
      let!(:split) { create(:freight_split, tenant:, freight_split_rule: rule) }

      scenario 'removes the rule with its splits' do
        visit freight_split_rules_path

        expect(page).to have_css("#freight_split_rule_#{rule.id} a[data-turbo-confirm='Tem certeza que deseja excluir este rateio?']")

        expect { page.driver.submit :delete, freight_split_rule_path(rule), {} }
          .to change(FreightSplitRule, :count).by(-1).and change(FreightSplit, :count).by(-1)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(page).to have_current_path(freight_split_rules_path)
        expect(page).to have_text('Rateio excluído com sucesso.')
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }
    let!(:rule) { create(:freight_split_rule, tenant:, customer_group: usiminas) }

    before { login_as(operator, scope: :user) }

    context 'without access to the rules' do
      scenario 'is sent back with an access denied message' do
        visit freight_split_rules_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the rules' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'lists the rules without the management actions' do
        visit freight_split_rules_path

        expect(FreightSplitRule.count).to eq(1)
        expect(html_table_to_rows.last).to eq(['Usiminas x Ferrosider', 'USIMINAS', 'Ipatinga/MG', '12/2026', 'R$ 500,00', 'Exportação', 'INT6R01', 'Ativo', ''])
        expect(page).to have_no_link('Novo Rateio')
      end

      scenario 'cannot change a rule through a forged request' do
        page.driver.submit :patch, freight_split_rule_path(rule), { freight_split_rule: { rate: '900,00' } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(rule.reload.rate_cents).to eq(50_000)
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:rule) { create(:freight_split_rule, tenant:, customer_group: usiminas) }

    before { login_as(owner, scope: :user) }

    scenario 'keeps the essential columns and collapses the actions into a menu' do
      visit freight_split_rules_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'NOME')
      expect(page).to have_no_css('th', text: 'VIGÊNCIA')

      within("#freight_split_rule_#{rule.id}") do
        click_button 'Opções'
        click_on 'Alterar'
      end

      expect(page).to have_current_path(edit_freight_split_rule_path(rule))
      expect(page).to have_select('Valor por tonelada vai para', selected: 'Exportação')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
