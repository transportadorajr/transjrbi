require 'rails_helper'

describe 'Anticipation rates' do
  around { |example| travel_to(Time.zone.local(2026, 12, 9, 12)) { example.run } }

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Taxas de antecipação', slug: 'anticipation_rates') }
  let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
  let(:headers) { ['Grupo de clientes', 'Vigente a partir de', 'Taxa por CT-e', 'Situação', 'Ações'] }

  context 'without a signed in user' do
    scenario 'redirects the listing to the login screen' do
      visit anticipation_rates_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'registers the first rate' do
      visit anticipation_rates_path

      expect(AnticipationRate.count).to eq(0)
      expect(page).to have_no_table

      click_on 'Nova Taxa'

      expect(page).to have_field('Vigente a partir de', with: '2026-12-09')

      select 'USIMINAS', from: 'Grupo de clientes'
      fill_in 'Taxa por CT-e (%)', with: '1,23608'

      expect { click_on 'Cadastrar Taxa' }.to change(AnticipationRate, :count).by(1)
        .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

      rate = AnticipationRate.last
      expect(page).to have_current_path(anticipation_rate_path(rate))
      expect(page).to have_text('Taxa cadastrada com sucesso. A antecipação dos CT-es será recalculada em segundo plano.')
      expect(rate).to have_attributes(tenant:, customer_group: usiminas, valid_from: Date.new(2026, 12, 9), percentage: BigDecimal('1.23608'))
    end

    context 'when the tenant has rates' do
      let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
      let!(:october) { create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 10, 1)) }
      let!(:december) { create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 12, 1), percentage: BigDecimal('1.3')) }
      let!(:january) { create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2027, 1, 1), percentage: 0) }
      let!(:gerdau_rate) { create(:anticipation_rate, tenant:, customer_group: gerdau, valid_from: Date.new(2026, 11, 1), percentage: 2) }
      let!(:other_rate) { create(:anticipation_rate, tenant: other_tenant) }

      before do
        create(:freight_expense, :anticipation, tenant:, anticipation_rate: october, amount_cents: 12_361)
        create(:freight_expense, :anticipation, tenant:, anticipation_rate: december, amount_cents: 13_000)
        create(:freight_expense, :anticipation, tenant: other_tenant, anticipation_rate: other_rate, amount_cents: 500)
      end

      scenario 'lists the rates of the tenant from the registrations menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Cadastros'
          click_on 'Taxas de antecipação'
        end

        expect(page).to have_css('h1.page-title', text: 'Taxas de antecipação')
        expect(tenant.anticipation_rates.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            headers,
            ['GERDAU', '01/11/2026', '2%', 'Vigente', 'Opções Visualizar Alterar Excluir'],
            ['USIMINAS', '01/01/2027', '0%', 'Agendada', 'Opções Visualizar Alterar Excluir'],
            ['USIMINAS', '01/12/2026', '1,3%', 'Vigente', 'Opções Visualizar Alterar Excluir'],
            ['USIMINAS', '01/10/2026', '1,23608%', 'Encerrada', 'Opções Visualizar Alterar Excluir'],
          ],
        )
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es com o desconto 2', 'Total de antecipação calculado R$ 253,61'])
      end

      scenario 'filters by the group and sorts by the validity' do
        visit anticipation_rates_path(customer_group_id: usiminas.id, sort: 'valid_from', direction: 'asc')

        expect(tenant.anticipation_rates.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            headers,
            ['USIMINAS', '01/10/2026', '1,23608%', 'Encerrada', 'Opções Visualizar Alterar Excluir'],
            ['USIMINAS', '01/12/2026', '1,3%', 'Vigente', 'Opções Visualizar Alterar Excluir'],
            ['USIMINAS', '01/01/2027', '0%', 'Agendada', 'Opções Visualizar Alterar Excluir'],
          ],
        )
      end

      scenario 'shows a rate with the discount calculated with it' do
        visit anticipation_rate_path(october)

        expect(page).to have_css('h1.page-title', text: 'Taxa de antecipação de 01/10/2026')
        expect(dl_to_hash('#anticipation_rate_data')).to eq(
          'Grupo de clientes' => 'USIMINAS',
          'Vigente a partir de' => '01/10/2026',
          'Taxa por CT-e' => '1,23608%',
          'Situação' => 'Encerrada',
          'CT-es com o desconto' => '1',
          'Total de antecipação calculado' => 'R$ 123,61',
        )
      end

      scenario 'changes a rate and recalculates the discount' do
        visit anticipation_rate_path(december)
        click_on 'Alterar'

        expect(page).to have_field('Taxa por CT-e (%)', with: '1,3')

        fill_in 'Vigente a partir de', with: '2026-12-02'
        fill_in 'Taxa por CT-e (%)', with: '1,41234'

        expect { click_on 'Salvar Alterações' }.to not_change(AnticipationRate, :count)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(page).to have_text('Taxa atualizada com sucesso.')
        expect(december.reload).to have_attributes(customer_group: usiminas, valid_from: Date.new(2026, 12, 2), percentage: BigDecimal('1.41234'))
      end

      scenario 'shows the errors of the form' do
        visit edit_anticipation_rate_path(december)
        fill_in 'Vigente a partir de', with: '2026-10-01'
        fill_in 'Taxa por CT-e (%)', with: '100'

        expect { click_on 'Salvar Alterações' }.to not_have_enqueued_job(FreightExpenses::CalculateJob)

        expect(page).to have_text('Vigente a partir de já tem outra taxa deste grupo com esta vigência')
        expect(page).to have_text('Taxa por CT-e (%) deve ser maior ou igual a 0 e menor que 100')
        expect(december.reload.percentage).to eq(BigDecimal('1.3'))
      end

      scenario 'removes a rate and recalculates the discount' do
        visit anticipation_rates_path

        expect do
          within("#anticipation_rate_#{december.id} .inline-actions") { click_on 'Excluir' }
        end.to change(AnticipationRate, :count).by(-1).and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(page).to have_text('Taxa excluída com sucesso.')
        expect(tenant.freight_expenses.anticipation.pluck(:anticipation_rate_id)).to eq([october.id])
      end

      scenario 'does not open a rate of another tenant' do
        visit anticipation_rate_path(other_rate)

        expect(page.status_code).to eq(404)
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:) }
    let!(:rate) { create(:anticipation_rate, tenant:, customer_group: usiminas, valid_from: Date.new(2026, 10, 1)) }

    before { login_as(operator, scope: :user) }

    scenario 'is sent back without access to the rates' do
      visit anticipation_rates_path

      expect(page).to have_current_path(root_path)
      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end

    context 'with read access to the rates' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'sees the rates without changing them' do
        visit anticipation_rates_path

        expect(AnticipationRate.count).to eq(1)
        expect(html_table_to_rows).to eq([headers, ['USIMINAS', '01/10/2026', '1,23608%', 'Vigente', '']])
        expect(page).to have_no_link('Nova Taxa')

        page.driver.submit :patch, anticipation_rate_path(rate), { anticipation_rate: { percentage: '5' } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(rate.reload.percentage).to eq(BigDecimal('1.23608'))
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      create(:anticipation_rate, tenant:, customer_group: usiminas)
      login_as(owner, scope: :user)
    end

    scenario 'keeps the essential columns of the listing without scrolling sideways' do
      visit anticipation_rates_path
      use_mobile_screen

      expect(AnticipationRate.count).to eq(1)
      expect(page).to have_css('th', text: 'GRUPO DE CLIENTES')
      expect(page).to have_css('th', text: 'VIGENTE A PARTIR DE')
      expect(page).to have_no_css('th', text: 'TAXA POR CT-E')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'stacks the fields of the form without scrolling sideways' do
      visit new_anticipation_rate_path
      use_mobile_screen

      expect(page).to have_field('Taxa por CT-e (%)')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
