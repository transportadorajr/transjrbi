require 'rails_helper'

describe 'HR pendencies', :hr do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resources) do
    %w[hr hr_pendencies employees life_insurances emergency_contacts risk_assessments vacations work_schedules]
      .index_with { |slug| create(:resource, slug:) }
  end
  let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', company_type: 'mme') }
  let!(:bruno) { create(:employee, tenant:, name: 'BRUNO COSTA', legal_id: '52998224725', company_type: 'mme') }
  let!(:carlos) { create(:employee, tenant:, name: 'CARLOS LIMA', legal_id: '39053344705', company_type: 'mm_espinola') }
  let!(:edson) do
    create(:employee, tenant:, name: 'EDSON ROCHA', legal_id: '86288366757', company_type: 'mm_espinola', admitted_on: Date.new(2024, 10, 1))
  end

  around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

  before do
    [ana, carlos, edson].each { |employee| create(:life_insurance, employee:) }
    [ana, bruno, edson].each { |employee| create(:emergency_contact, employee:) }
    create(:risk_assessment, employee: carlos, valid_until: Date.new(2026, 11, 20))
    create(:employee, tenant:, name: 'INATIVO SEM SEGURO', legal_id: nil, activated: false)
    create(:employee, tenant: other_tenant, name: 'FUNCIONÁRIO DE OUTRA')
  end

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects the panel to the login screen' do
      visit hr_pendencies_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'lands on the panel when entering the HR module' do
      visit '/'

      expect(page).to have_current_path(hr_pendencies_path)
      expect(page).to have_css('h1.page-title', text: 'Pendências do RH')
    end

    scenario 'lists the active employees with pendencies from the HR menu' do
      visit employees_path
      within('.sidebar-desktop') { click_on 'Pendências' }

      expect(page).to have_current_path(hr_pendencies_path)
      expect(Employee.count).to eq(6)
      expect(html_table_to_rows).to eq(
        [
          ['Nome', 'Empresa', 'Pendências', 'Ações'],
          ['BRUNO COSTA', 'MME', 'Sem seguro de vida', ''],
          ['CARLOS LIMA', 'MM Espinola', 'Sem contato de emergência Pesquisa de Ger. Risco vencida', ''],
          ['EDSON ROCHA', 'MM Espinola', 'Férias vencidas', ''],
        ],
      )
      expect(page).to have_css('.badge.bg-purple-subtle.text-purple', text: 'Sem seguro de vida')
      expect(page).to have_css('.badge.bg-cyan-subtle.text-cyan', text: 'Sem contato de emergência')
      expect(page).to have_css('.badge.bg-pink-subtle.text-pink', text: 'Férias vencidas')
      expect(page).to have_no_text('ANA PAULA')
      expect(page).to have_no_text('INATIVO SEM SEGURO')
      expect(page).to have_no_text('FUNCIONÁRIO DE OUTRA')
    end

    scenario 'opens the list of the last filter downwards over the modal', :js do
      page.current_window.resize_to(1200, 480)
      visit hr_pendencies_path
      find(:link, href: '#filtersModal').click

      within_modal('#filtersModal') { expect(page).to have_css('#area_type_select') }
      expect_select2_over_modal('#area_type_select')
    end

    scenario 'opens the list of the last filter downwards over the modal on a phone screen', :js do
      use_mobile_screen(width: 360, height: 480)
      visit hr_pendencies_path
      find(:link, href: '#filtersModal').click

      within_modal('#filtersModal') { expect(page).to have_css('#area_type_select') }
      expect_select2_over_modal('#area_type_select')
    end

    scenario 'counts the employees of each pendency' do
      visit hr_pendencies_path

      expect(all('.counter-card').map { |card| card.text.squish }).to eq(
        [
          'Sem seguro de vida 1', 'Sem contato de emergência 1', 'Pesquisa de Ger. Risco vencida 1', 'Pesquisa de Ger. Risco vence em até 30 dias 0',
          'Férias vencidas 1', 'Férias vencem em até 60 dias 0', 'Folgas irregulares 0', 'Experiência vence em até 7 dias 0',
          'Rescisão a pagar 0'
        ],
      )
      expect(all('.counter-value').map { |value| value[:class].split.grep(/\Avalue-/) }).to eq(
        [['value-purple'], ['value-cyan'], ['value-danger'], ['value-orange'], ['value-pink'], ['value-primary'], ['value-warning'],
         ['value-teal'], ['value-dark']],
      )
      expect(all('.counter-icon-wrap i').pluck(:class)).to eq(
        ['bi bi-shield-x', 'bi bi-telephone-x', 'bi bi-file-earmark-x', 'bi bi-hourglass-split', 'bi bi-calendar-x', 'bi bi-calendar-event',
         'bi bi-calendar2-week', 'bi bi-hourglass-bottom', 'bi bi-person-dash'],
      )
    end

    context 'when an employee is in the experience period and another one was dismissed' do
      let!(:julia) do
        create(:employee, tenant:, name: 'JULIA ALVES', legal_id: '74682489070', company_type: 'mme', admitted_on: Date.new(2026, 10, 14))
      end
      let!(:kleber) do
        create(:employee, tenant:, name: 'KLEBER SOUZA', legal_id: '15350946056', activated: false, dismissed_on: Date.new(2026, 11, 10))
      end

      before do
        create(:life_insurance, employee: julia)
        create(:emergency_contact, employee: julia)
        create(:employee, tenant:, name: 'LUIZ PAGO', legal_id: nil, activated: false, dismissed_on: Date.new(2026, 11, 2),
                          severance_paid_on: Date.new(2026, 11, 10))
      end

      scenario 'lists the ending experience and the unpaid severance with a link to the employee' do
        visit hr_pendencies_path(pendency: 'experience_ending')

        expect(Employee.count).to eq(9)
        expect(html_table_to_rows).to eq(
          [['Nome', 'Empresa', 'Pendências', 'Ações'], ['JULIA ALVES', 'MME', 'Experiência vence em até 7 dias', '']],
        )
        expect(page).to have_link('Experiência vence em até 7 dias', href: employee_path(julia))

        visit hr_pendencies_path(pendency: 'severance_pending')

        expect(html_table_to_rows).to eq(
          [['Nome', 'Empresa', 'Pendências', 'Ações'], ['KLEBER SOUZA', 'TransJR', 'Rescisão a pagar', '']],
        )
        expect(page).to have_link('Rescisão a pagar', href: employee_path(kleber))
        expect(page).to have_css('.badge.bg-dark-subtle.text-dark', text: 'Rescisão a pagar')
        expect(page).to have_no_text('LUIZ PAGO')
        expect(all('.counter-card').last(2).map { |card| card.text.squish }).to eq(
          ['Experiência vence em até 7 dias 1', 'Rescisão a pagar 1'],
        )
      end
    end

    scenario 'filters the employees by pendency, name and company' do
      visit hr_pendencies_path(pendency: 'risk_assessment_expired')

      expect(Employee.count).to eq(6)
      expect(html_table_to_rows).to eq([['Nome', 'Empresa', 'Pendências', 'Ações'], ['CARLOS LIMA', 'MM Espinola', 'Sem contato de emergência Pesquisa de Ger. Risco vencida', '']])

      visit hr_pendencies_path(name: 'edson')

      expect(html_table_to_rows).to eq([['Nome', 'Empresa', 'Pendências', 'Ações'], ['EDSON ROCHA', 'MM Espinola', 'Férias vencidas', '']])

      visit hr_pendencies_path(company_type: 'mme')

      expect(html_table_to_rows).to eq([['Nome', 'Empresa', 'Pendências', 'Ações'], ['BRUNO COSTA', 'MME', 'Sem seguro de vida', '']])
    end

    context 'when the employees have job positions of different areas' do
      let!(:truck_driver) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
      let!(:mechanic) { create(:job_position, tenant:, name: 'MECÂNICO', area_type: 'mechanic') }
      let!(:clerk) { create(:job_position, tenant:, name: 'AUXILIAR ADMINISTRATIVO') }

      before do
        bruno.update!(job_position: truck_driver)
        carlos.update!(job_position: mechanic)
        edson.update!(job_position: clerk)
      end

      scenario 'filters the employees by area keeping the counters of the area' do
        visit hr_pendencies_path(area_type: %w[mechanic])

        expect(Employee.count).to eq(6)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Empresa', 'Pendências', 'Ações'],
            ['CARLOS LIMA', 'MM Espinola', 'Sem contato de emergência Pesquisa de Ger. Risco vencida', ''],
          ],
        )
        expect(all('.counter-card').first(3).map { |card| card.text.squish }).to eq(
          ['Sem seguro de vida 0', 'Sem contato de emergência 1', 'Pesquisa de Ger. Risco vencida 1'],
        )

        visit hr_pendencies_path(area_type: %w[driver administrative])

        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Empresa', 'Pendências', 'Ações'],
            ['BRUNO COSTA', 'MME', 'Sem seguro de vida', ''],
            ['EDSON ROCHA', 'MM Espinola', 'Férias vencidas', ''],
          ],
        )
      end

      scenario 'chooses more than one area in the filters', :js do
        visit hr_pendencies_path
        find(:link, href: '#filtersModal').click

        within('#area_type_select') do
          find('.select2-trigger').click
          find('.select2-option', text: 'Mecânicos').click
          find('.select2-option', text: 'Motoristas').click

          expect(all('.select2-tag__label').map(&:text)).to eq(%w[Mecânicos Motoristas])
          find('.select2-trigger').click
        end
        click_on 'Aplicar Filtros'

        expect(page).to have_no_css('td', text: 'EDSON ROCHA')
        expect(page).to have_css('tbody tr', count: 2)
        expect(Employee.count).to eq(6)
        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['BRUNO COSTA', 'CARLOS LIMA'])
      end
    end

    scenario 'sorts the employees by name' do
      visit hr_pendencies_path(sort: 'name', direction: 'desc')

      expect(Employee.count).to eq(6)
      expect(html_table_to_rows).to eq([['Nome', 'Empresa', 'Pendências', 'Ações'], ['EDSON ROCHA', 'MM Espinola', 'Férias vencidas', ''], ['CARLOS LIMA', 'MM Espinola', 'Sem contato de emergência Pesquisa de Ger. Risco vencida', ''], ['BRUNO COSTA', 'MME', 'Sem seguro de vida', '']])
    end

    scenario 'opens the page of an employee with pendencies' do
      visit hr_pendencies_path
      within("#employee_#{bruno.id}") { click_on 'Visualizar' }

      expect(page).to have_current_path(employee_path(bruno))
    end

    scenario 'opens the screen where a pendency is solved' do
      visit hr_pendencies_path
      within("#employee_#{carlos.id}") { click_on 'Sem contato de emergência' }

      expect(page).to have_current_path(emergency_contacts_path(name: 'CARLOS LIMA', contact: 'missing'))

      visit hr_pendencies_path
      within("#employee_#{edson.id}") { click_on 'Férias vencidas' }

      expect(page).to have_current_path(vacation_balances_path(name: 'EDSON ROCHA', status: 'overdue'))
    end

    context 'when an employee is more than 30 days without a day off' do
      before do
        create(:work_schedule_day, employee: bruno, date: Date.new(2026, 10, 20))
        [ana, carlos, edson].each { |employee| create(:work_schedule_day, employee:, date: Date.new(2026, 11, 16)) }
      end

      scenario 'counts the employee in the irregular days off' do
        visit hr_pendencies_path(pendency: 'irregular_days_off')

        expect(Employee.count).to eq(6)
        expect(html_table_to_rows).to eq([['Nome', 'Empresa', 'Pendências', 'Ações'], ['BRUNO COSTA', 'MME', 'Sem seguro de vida Folgas irregulares', '']])

        within("#employee_#{bruno.id}") { click_on 'Folgas irregulares' }

        expect(page).to have_current_path(work_schedules_path(name: 'BRUNO COSTA', alert: 'any'))
        expect(html_table_to_rows.map { |row| [row.first, row[-2]] }).to eq([%w[Nome Avisos], ['BRUNO COSTA', 'Mais de 30 dias sem folga']])
      end
    end

    context 'when every active employee is up to date' do
      before do
        create(:life_insurance, employee: bruno)
        create(:emergency_contact, employee: carlos)
        RiskAssessment.update_all(valid_until: Date.new(2027, 5, 11))
        create(:vacation, employee: edson, acquisition_start_on: Date.new(2024, 10, 1), start_on: Date.new(2025, 11, 1),
                          end_on: Date.new(2025, 11, 30))
      end

      scenario 'shows the empty panel' do
        visit hr_pendencies_path

        expect(Employee.count).to eq(6)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end
  end

  context 'when a user reads only some screens of the HR module', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      %w[hr hr_pendencies life_insurances].each { |slug| create(:access, user: operator, resource: resources[slug]) }
      login_as(operator, scope: :user)
    end

    scenario 'sees only the pendencies of the screens the user can read' do
      visit hr_pendencies_path

      expect(Employee.count).to eq(6)
      expect(html_table_to_rows).to eq([['Nome', 'Empresa', 'Pendências', 'Ações'], ['BRUNO COSTA', 'MME', 'Sem seguro de vida', '']])
      expect(all('.counter-card').map { |card| card.text.squish }).to eq(['Sem seguro de vida 1'])
    end
  end

  context 'when a user of the HR module cannot read the panel', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      %w[hr employees].each { |slug| create(:access, user: operator, resource: resources[slug]) }
      login_as(operator, scope: :user)
    end

    scenario 'does not open the panel' do
      visit hr_pendencies_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_css('h1.page-title', text: 'Pendências do RH')
      expect(page).to have_no_link('Pendências')
    end
  end

  context 'when the owner is signed in on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'keeps the name and the pendencies without scrolling sideways' do
      visit hr_pendencies_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'NOME')
      expect(page).to have_css('th', text: 'PENDÊNCIAS')
      expect(page).to have_no_css('th', text: 'EMPRESA')

      within("#employee_#{bruno.id}") { click_on 'Visualizar' }

      expect(page).to have_current_path(employee_path(bruno))
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
