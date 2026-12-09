require 'rails_helper'

describe 'Insurance rates' do
  around { |example| travel_to(Time.zone.local(2026, 12, 9, 12)) { example.run } }

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Alíquotas de seguro', slug: 'insurance_rates') }

  context 'without a signed in user' do
    scenario 'redirects the listing to the login screen' do
      visit insurance_rates_path

      expect(page).to have_current_path(new_user_session_path)
    end

    scenario 'does not create a rate' do
      expect do
        page.driver.submit :post, insurance_rates_path, { insurance_rate: { valid_from: '2026-12-09', insurance_percentage: '0,03' } }
      end.not_to change(InsuranceRate, :count)

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when the tenant has no rate' do
      scenario 'warns that the cargo insurance is not calculated' do
        visit insurance_rates_path

        expect(InsuranceRate.count).to eq(0)
        expect(page).to have_css('#missing_insurance_rate', text: 'Nenhuma alíquota de seguro cadastrada')
        expect(page).to have_no_table
      end

      scenario 'registers the first rate from the default values' do
        visit insurance_rates_path
        click_on 'Nova Alíquota'

        expect(page).to have_field('Vigente a partir de', with: '2026-12-09')
        expect(page).to have_field('Alíquota do seguro (%)', with: '0,022')
        expect(page).to have_field('IOF do seguro nacional (%)', type: 'number', with: '0')
        expect(page).to have_field('Alíquota do seguro internacional (%)', with: '0,065')
        expect(page).to have_field('IOF do seguro internacional (%)', type: 'number', with: '7.38')

        expect { click_on 'Cadastrar Alíquota' }.to change(InsuranceRate, :count).by(1)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        rate = InsuranceRate.last
        expect(page).to have_current_path(insurance_rate_path(rate))
        expect(page).to have_text('Alíquota cadastrada com sucesso. O seguro dos CT-es será recalculado em segundo plano.')
        expect(rate).to have_attributes(
          tenant:, valid_from: Date.new(2026, 12, 9), insurance_percentage: BigDecimal('0.022'), national_iof_percentage: BigDecimal('0'),
          international_insurance_percentage: BigDecimal('0.065'), iof_percentage: BigDecimal('7.38')
        )
      end
    end

    context 'when the tenant has rates of several validities' do
      let!(:october) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1)) }
      let!(:december) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 12, 1), insurance_percentage: BigDecimal('0.025')) }
      let!(:january) do
        create(:insurance_rate, tenant:, valid_from: Date.new(2027, 1, 1), insurance_percentage: BigDecimal('0.03'),
                                national_iof_percentage: BigDecimal('7.38'), international_insurance_percentage: BigDecimal('0.07'), iof_percentage: BigDecimal('6.38'))
      end

      before do
        create(:insurance_rate, tenant: other_tenant, valid_from: Date.new(2026, 11, 1), insurance_percentage: BigDecimal('0.05'))
        create(:freight_expense, :insurance, tenant:, insurance_rate: october, amount_cents: 197)
        create(:freight_expense, :insurance, tenant:, insurance_rate: december, amount_cents: 212)
        create(:freight_expense, :insurance, tenant: other_tenant, amount_cents: 500)
      end

      scenario 'lists the rates of the tenant from the registrations menu with the one in force today' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Cadastros'
          click_on 'Alíquotas de seguro'
        end

        expect(page).to have_current_path(insurance_rates_path)
        expect(page).to have_css('h1.page-title', text: 'Alíquotas de seguro')
        expect(tenant.insurance_rates.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Vigente a partir de', 'Alíquota do seguro', 'IOF do seguro nacional', 'Alíquota do seguro internacional',
             'IOF do seguro internacional', 'Situação', 'Ações'],
            ['01/01/2027', '0,03%', '7,38%', '0,07%', '6,38%', 'Agendada', 'Opções Visualizar Alterar Excluir'],
            ['01/12/2026', '0,025%', '0%', '0,065%', '7,38%', 'Vigente', 'Opções Visualizar Alterar Excluir'],
            ['01/10/2026', '0,022%', '0%', '0,065%', '7,38%', 'Encerrada', 'Opções Visualizar Alterar'],
          ],
        )
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es com o seguro 2', 'Total de seguro calculado R$ 4,09'])
        expect(page).to have_no_css('#missing_insurance_rate')
      end

      scenario 'filters the rates by the start of the validity' do
        visit insurance_rates_path(start_date: '2026-11-01', end_date: '2026-12-31')

        expect(tenant.insurance_rates.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Vigente a partir de', 'Alíquota do seguro', 'IOF do seguro nacional', 'Alíquota do seguro internacional',
             'IOF do seguro internacional', 'Situação', 'Ações'],
            ['01/12/2026', '0,025%', '0%', '0,065%', '7,38%', 'Vigente', 'Opções Visualizar Alterar Excluir'],
          ],
        )
      end

      scenario 'shows a rate with the insurance calculated with it' do
        visit insurance_rate_path(december)

        expect(page).to have_css('h1.page-title', text: 'Alíquota de seguro de 01/12/2026')
        expect(dl_to_hash('#insurance_rate_data')).to eq(
          'Vigente a partir de' => '01/12/2026',
          'Alíquota do seguro' => '0,025%',
          'IOF do seguro nacional' => '0%',
          'Alíquota do seguro internacional' => '0,065%',
          'IOF do seguro internacional' => '7,38%',
          'Situação' => 'Vigente',
          'CT-es com o seguro' => '1',
          'Total de seguro calculado' => 'R$ 2,12',
        )
      end

      scenario 'registers a new validity copying the percentages in force' do
        visit new_insurance_rate_path

        expect(page).to have_field('Alíquota do seguro (%)', with: '0,025')

        fill_in 'Vigente a partir de', with: '2027-02-01'
        fill_in 'Alíquota do seguro (%)', with: '0,04'

        expect { click_on 'Cadastrar Alíquota' }.to change(InsuranceRate, :count).by(1)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(InsuranceRate.last).to have_attributes(
          tenant:, valid_from: Date.new(2027, 2, 1), insurance_percentage: BigDecimal('0.04'),
          international_insurance_percentage: BigDecimal('0.065'), iof_percentage: BigDecimal('7.38')
        )
      end

      scenario 'refuses a second rate with the same validity' do
        visit new_insurance_rate_path
        fill_in 'Vigente a partir de', with: '2026-12-01'

        expect { click_on 'Cadastrar Alíquota' }.not_to change(InsuranceRate, :count)

        expect(page).to have_text('Vigente a partir de já tem outra alíquota com esta vigência')
      end

      scenario 'changes a rate and recalculates the insurance' do
        visit insurance_rate_path(december)
        click_on 'Alterar'

        expect(page).to have_current_path(edit_insurance_rate_path(december))
        expect(page).to have_field('Vigente a partir de', with: '2026-12-01')

        fill_in 'Vigente a partir de', with: '2026-12-02'
        fill_in 'Alíquota do seguro (%)', with: '0,026'
        fill_in 'IOF do seguro nacional (%)', with: '7.38'
        fill_in 'Alíquota do seguro internacional (%)', with: '0,07'
        fill_in 'IOF do seguro internacional (%)', with: '6.38'

        expect { click_on 'Salvar Alterações' }.to not_change(InsuranceRate, :count)
          .and have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)

        expect(page).to have_current_path(insurance_rate_path(december))
        expect(page).to have_text('Alíquota atualizada com sucesso. O seguro dos CT-es será recalculado em segundo plano.')
        expect(december.reload).to have_attributes(
          valid_from: Date.new(2026, 12, 2), insurance_percentage: BigDecimal('0.026'), national_iof_percentage: BigDecimal('7.38'),
          international_insurance_percentage: BigDecimal('0.07'), iof_percentage: BigDecimal('6.38')
        )
      end

      scenario 'shows the errors of the percentages' do
        visit edit_insurance_rate_path(december)
        fill_in 'Alíquota do seguro (%)', with: ''
        fill_in 'IOF do seguro nacional (%)', with: '-1'
        fill_in 'Alíquota do seguro internacional (%)', with: '0'
        fill_in 'IOF do seguro internacional (%)', with: '100'

        expect { click_on 'Salvar Alterações' }.to not_have_enqueued_job(FreightExpenses::CalculateJob)

        expect(page).to have_text('Alíquota do seguro (%) deve ser maior que 0 e menor que 100')
        expect(page).to have_text('IOF do seguro nacional (%) deve ser maior ou igual a 0 e menor que 100')
        expect(page).to have_text('Alíquota do seguro internacional (%) deve ser maior que 0 e menor que 100')
        expect(page).to have_text('IOF do seguro internacional (%) deve ser maior ou igual a 0 e menor que 100')
        expect(december.reload.insurance_percentage).to eq(BigDecimal('0.025'))
      end

      scenario 'shows the IOF of the rate in numeric fields' do
        visit edit_insurance_rate_path(january)

        expect(page).to have_field('IOF do seguro nacional (%)', type: 'number', with: '7.38')
        expect(page).to have_field('IOF do seguro internacional (%)', type: 'number', with: '6.38')
      end

      scenario 'refuses a text typed in the IOF fields' do
        visit edit_insurance_rate_path(december)
        fill_in 'IOF do seguro nacional (%)', with: 'sete'
        fill_in 'IOF do seguro internacional (%)', with: ''

        expect { click_on 'Salvar Alterações' }.to not_have_enqueued_job(FreightExpenses::CalculateJob)

        expect(page).to have_text('IOF do seguro nacional (%) não é um número')
        expect(page).to have_text('IOF do seguro internacional (%) não pode ficar em branco')
        expect(december.reload).to have_attributes(national_iof_percentage: BigDecimal('0'), iof_percentage: BigDecimal('7.38'))
      end

      scenario 'removes a later rate, handing its insurance to the previous one' do
        visit insurance_rates_path

        within("#insurance_rate_#{december.id} .inline-actions") { click_on 'Excluir' }

        expect(page).to have_current_path(insurance_rates_path)
        expect(page).to have_text('Alíquota excluída com sucesso.')
        expect(InsuranceRate.exists?(december.id)).to be(false)
        expect(tenant.insurance_rates.count).to eq(2)
        expect(tenant.freight_expenses.insurance.pluck(:insurance_rate_id)).to all(eq(october.id))
      end

      scenario 'offers no removal of the first rate' do
        visit insurance_rates_path

        within("#insurance_rate_#{october.id}") { expect(page).to have_no_link('Excluir', visible: :all) }
      end

      scenario 'keeps the first rate when its removal is forged' do
        expect { page.driver.submit :delete, insurance_rate_path(october), {} }.not_to change(InsuranceRate, :count)

        expect(page).to have_text('A primeira alíquota de seguro não pode ser excluída')
      end

      scenario 'does not open a rate of another tenant' do
        visit insurance_rate_path(InsuranceRate.find_by!(tenant: other_tenant))

        expect(page.status_code).to eq(404)
      end
    end

    scenario 'sends the old address of the screen to the listing' do
      visit '/insurance_rate'

      expect(page).to have_current_path(insurance_rates_path)
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }
    let!(:insurance_rate) { create(:insurance_rate, tenant:, valid_from: Date.new(2026, 10, 1)) }

    before { login_as(operator, scope: :user) }

    context 'without access to the rates' do
      scenario 'is sent back with an access denied message' do
        visit insurance_rates_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the rates' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'shows the rates without the actions that change them' do
        visit insurance_rates_path

        expect(InsuranceRate.count).to eq(1)
        expect(html_table_to_rows).to eq(
          [
            ['Vigente a partir de', 'Alíquota do seguro', 'IOF do seguro nacional', 'Alíquota do seguro internacional',
             'IOF do seguro internacional', 'Situação', 'Ações'],
            ['01/10/2026', '0,022%', '0%', '0,065%', '7,38%', 'Vigente', ''],
          ],
        )
        expect(page).to have_no_link('Nova Alíquota')

        visit insurance_rate_path(insurance_rate)

        expect(page).to have_css('h1.page-title', text: 'Alíquota de seguro de 01/10/2026')
        expect(page).to have_no_link('Alterar', exact: true)
      end

      scenario 'cannot change the rate through a forged request' do
        page.driver.submit :patch, insurance_rate_path(insurance_rate), { insurance_rate: { insurance_percentage: '5' } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(insurance_rate.reload.insurance_percentage).to eq(BigDecimal('0.022'))
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      create(:insurance_rate, tenant:)
      login_as(owner, scope: :user)
    end

    scenario 'keeps the essential columns of the listing without scrolling sideways' do
      visit insurance_rates_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'VIGENTE A PARTIR DE')
      expect(page).to have_no_css('th', text: 'IOF DO SEGURO NACIONAL')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'stacks the fields of the form without scrolling sideways' do
      visit new_insurance_rate_path
      use_mobile_screen

      expect(page).to have_field('Vigente a partir de')
      expect(page).to have_field('Alíquota do seguro (%)')
      expect(page).to have_field('IOF do seguro nacional (%)')
      expect(page).to have_field('IOF do seguro internacional (%)')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
