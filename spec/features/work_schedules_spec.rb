require 'rails_helper'

describe 'Work schedules', :hr do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:hr_resource) { create(:resource, name: 'Módulo de RH', slug: 'hr', writable: false) }
  let!(:resource) { create(:resource, name: 'Escala de folgas', slug: 'work_schedules') }

  def work_schedule_days
    all('#work_schedule_days li').map { |item| item.all(:xpath, './span').map { |span| span.text.squish } }
  end

  around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects the schedule to the login screen' do
      visit work_schedules_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the HR flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the schedule' do
      visit work_schedules_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when the owner is signed in', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no employees in the schedule' do
      before { create(:employee, tenant:, work_schedule_type: 'not_scheduled') }

      scenario 'shows the empty state message' do
        visit work_schedules_path

        expect(Employee.count).to eq(1)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when an employee is on vacation' do
      let!(:maria) { create(:employee, tenant:, name: 'MARIA LIMA', legal_id: '11144477735', admitted_on: Date.new(2025, 1, 5)) }

      before { create(:vacation, employee: maria, start_on: Date.new(2026, 11, 25), end_on: Date.new(2026, 12, 14)) }

      scenario 'exports the vacation days as days off of the week', :xlsx_service, flipper: { hr: :tenant } do
        visit work_schedules_path
        click_on 'Exportar Excel'

        expect(Vacation.count).to eq(1)
        expect(downloaded_xlsx_records.map { it.slice('Nome', 'Folgas na semana') }).to eq([{ 'Nome' => 'MARIA LIMA', 'Folgas na semana' => 2 }])
      end

      scenario 'shows the vacation days on the schedule without warnings' do
        visit work_schedules_path

        expect(Vacation.count).to eq(1)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
            ['MARIA LIMA', '2 de 2 folgas (férias)', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
          ],
        )

        within('#work_schedule_table') { click_on 'MARIA LIMA' }

        expect(work_schedule_days).to eq(
          [
            ['22/11/2026 (domingo)', 'Trabalho'], ['23/11/2026 (segunda-feira)', 'Trabalho'], ['24/11/2026 (terça-feira)', 'Trabalho'],
            ['25/11/2026 (quarta-feira)', 'Férias'], ['26/11/2026 (quinta-feira)', 'Férias'], ['27/11/2026 (sexta-feira)', 'Férias'],
            ['28/11/2026 (sábado)', 'Férias']
          ],
        )
      end
    end

    context 'when there are employees in the schedule' do
      let!(:driver) { create(:driver, tenant:, code: 501) }
      let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', company_type: 'transjr', driver:) }
      let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', company_type: 'mme') }
      let!(:base_city) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }
      let!(:away_city) { create(:city, tenant:, name: 'Cubatão', state: 'SP') }

      before do
        create(:employee, tenant:, name: 'FORA DA ESCALA', legal_id: '39053344705', work_schedule_type: 'not_scheduled')
        create(:employee, tenant: other_tenant, name: 'FUNCIONÁRIO DE OUTRA')
        manifest = create(:atua_manifest, tenant:, trip_started_at: Time.zone.local(2026, 11, 20, 8),
                                          closed_at: Time.zone.local(2026, 11, 24, 18))
        transport_document = create(:atua_transport_document, tenant:, driver_code: 501)
        create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: transport_document.number)
        create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 25), city: base_city)
        create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 26), city: away_city)
        create(:work_schedule_day, :leave, employee: ana, date: Date.new(2026, 11, 23))
      end

      scenario 'shows the week from the HR menu' do
        visit employees_path
        within('.sidebar-desktop') do
          click_on 'Ausências'
          click_on 'Escala de folgas'
        end

        expect(page).to have_current_path(work_schedules_path)
        expect(page).to have_css('.page-header', text: 'Semana de 22/11/2026 a 28/11/2026')
        expect(Employee.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
            ['ANA PAULA', '0 de 2 folgas', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
            ['JOSE SILVA', '2 de 2 folgas', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
          ],
        )
        expect(page).to have_no_text('Em viagem')
        expect(page).to have_no_text('FORA DA ESCALA')
        expect(page).to have_no_text('FUNCIONÁRIO DE OUTRA')
      end

      scenario 'shows the days of the week of an employee' do
        visit work_schedules_path
        within('#work_schedule_table') { click_on 'JOSE SILVA' }

        expect(page).to have_current_path(work_schedule_path(jose, week: '2026-11-22'))
        expect(page).to have_css('.page-header', text: 'JOSE SILVA')
        expect(page).to have_css('.detail-card-title', text: 'Semana de 22/11/2026 a 28/11/2026')
        expect(dl_to_hash('#work_schedule_summary')).to eq(
          'Empresa' => 'TransJR', 'Folgas na semana' => '2 de 2 folgas', 'Dias sem folga' => '0 dias (última folga em 25/11/2026)',
          'Domingo de folga' => 'Sem domingo registrado', 'Avisos' => '-'
        )
        expect(work_schedule_days).to eq(
          [
            ['22/11/2026 (domingo)', 'Em viagem'], ['23/11/2026 (segunda-feira)', 'Em viagem'], ['24/11/2026 (terça-feira)', 'Em viagem'],
            ['25/11/2026 (quarta-feira)', 'Folga na baseIpatinga/MG'], ['26/11/2026 (quinta-feira)', 'Folga fora da baseCubatão/SP'],
            ['27/11/2026 (sexta-feira)', 'Trabalho'], ['28/11/2026 (sábado)', 'Trabalho']
          ],
        )
        expect(page).to have_link('Lançar folga ou afastamento')

        click_on 'Semana anterior'

        expect(page).to have_current_path(work_schedule_path(jose, week: '2026-11-15'))
        expect(work_schedule_days.last).to eq(['21/11/2026 (sábado)', 'Em viagem'])

        click_on 'Voltar para a escala'

        expect(page).to have_current_path(work_schedules_path(week: '2026-11-15'))
      end

      scenario 'does not show an employee out of the schedule' do
        visit work_schedule_path(Employee.find_by!(name: 'FORA DA ESCALA'))

        expect(page.status_code).to eq(404)
      end

      scenario 'does not show an employee of another tenant' do
        visit work_schedule_path(Employee.find_by!(name: 'FUNCIONÁRIO DE OUTRA'))

        expect(page.status_code).to eq(404)
      end

      scenario 'exports the week to a landscape PDF' do
        visit work_schedules_path(week: '2026-11-22')

        expect(page).to have_link('Exportar PDF', href: work_schedules_path(week: '2026-11-22', format: :pdf))

        visit work_schedules_path(week: '2026-11-22', format: :pdf)

        text = PDF::Inspector::Text.analyze(page.body).strings.join
        width, height = PDF::Inspector::Page.analyze(page.body).pages.first[:size]
        expect(page.response_headers['Content-Type']).to include('application/pdf')
        expect(width).to be > height
        expect(Employee.count).to eq(4)
        expect(text).to include('Relatório da Escala de Folgas', 'Semana de 22/11/2026 a 28/11/2026', 'ANA PAULA', 'JOSE SILVA',
                                'Em viagem', 'Afastamento', 'Sem domingo registrado', '2 registros listados.')
        expect(text).not_to include('FORA DA ESCALA', 'FUNCIONÁRIO DE OUTRA')
      end

      scenario 'exports the week to Excel', :xlsx_service, flipper: { hr: :tenant } do
        visit work_schedules_path(name: 'silva')
        click_on 'Exportar Excel'

        expect(page.response_headers['Content-Disposition']).to include('attachment', "escala-de-folgas-#{Date.current.iso8601}.xlsx")
        expect(Employee.count).to eq(4)
        expect(downloaded_xlsx_rows).to eq(
          [
            ['Nome', 'Empresa', 'dom 22/11', 'seg 23/11', 'ter 24/11', 'qua 25/11', 'qui 26/11', 'sex 27/11', 'sáb 28/11', 'Folgas na semana',
             'Domingo de folga', 'Avisos'],
            ['JOSE SILVA', 'TransJR', 'Em viagem', 'Em viagem', 'Em viagem', 'Folga na base (Ipatinga/MG)', 'Folga fora da base (Cubatão/SP)',
             'Trabalho', 'Trabalho', 2, 'Sem domingo registrado', nil],
          ],
        )
      end

      scenario 'moves to the next and back to the current week' do
        visit work_schedules_path
        click_on 'Próxima semana'

        expect(page).to have_current_path(work_schedules_path(week: '2026-11-29'))
        expect(page).to have_css('.page-header', text: 'Semana de 29/11/2026 a 05/12/2026')
        expect(Employee.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
            ['ANA PAULA', '0 de 2 folgas', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
            ['JOSE SILVA', '0 de 2 folgas', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
          ],
        )

        click_on 'Esta semana'

        expect(page).to have_css('.page-header', text: 'Semana de 22/11/2026 a 28/11/2026')
      end

      scenario 'filters the employees keeping the week' do
        visit work_schedules_path(week: '2026-11-18')
        fill_in 'Nome', with: 'silva'
        select 'TransJR', from: 'Empresa'
        click_on 'Aplicar Filtros'

        expect(page).to have_css('.page-header', text: 'Semana de 15/11/2026 a 21/11/2026')
        expect(Employee.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
            ['JOSE SILVA', '0 de 2 folgas', 'Sem domingo registrado', 'Menos de 2 folgas', 'Opções Visualizar Lançar folga ou afastamento'],
          ],
        )
      end

      context 'when the employees have job positions of different areas' do
        let!(:truck_driver) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
        let!(:clerk) { create(:job_position, tenant:, name: 'AUXILIAR ADMINISTRATIVO') }

        before do
          jose.update!(job_position: truck_driver)
          ana.update!(job_position: clerk)
        end

        scenario 'filters the employees by area keeping the week' do
          visit work_schedules_path(week: '2026-11-18')
          select 'Administrativo', from: 'Função'
          click_on 'Aplicar Filtros'

          expect(page).to have_css('.page-header', text: 'Semana de 15/11/2026 a 21/11/2026')
          expect(Employee.count).to eq(4)
          expect(html_table_to_rows).to eq(
            [
              ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
              ['ANA PAULA', '0 de 2 folgas', 'Sem domingo registrado', 'Menos de 2 folgas', 'Opções Visualizar Lançar folga ou afastamento'],
            ],
          )

          visit work_schedules_path(area_type: 'driver')

          expect(html_table_to_rows).to eq(
            [
              ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
              ['JOSE SILVA', '2 de 2 folgas', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
            ],
          )
        end

        scenario 'exports only the employees of the area to the PDF' do
          visit work_schedules_path(area_type: 'driver', format: :pdf)

          text = PDF::Inspector::Text.analyze(page.body).strings.join
          expect(text).to include('JOSE SILVA')
          expect(text).not_to include('ANA PAULA')
        end
      end
    end
  end

  context 'when the employees have Sunday deadlines', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:city) { create(:city, tenant:) }

    before do
      ana = create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', gender_type: 'female')
      jose = create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', gender_type: 'male')
      create(:employee, tenant:, name: 'PEDRO ALVES', legal_id: '39053344705', gender_type: 'male')
      create(:work_schedule_day, employee: ana, date: Date.new(2026, 11, 1), city:)
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 8), city:)
      login_as(owner, scope: :user)
    end

    scenario 'shows the Sunday off status of each employee' do
      visit work_schedules_path

      expect(Employee.count).to eq(3)
      expect(html_table_to_rows).to eq(
        [
          ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
          ['ANA PAULA', '0 de 2 folgas', 'Atrasado desde 15/11', 'Domingo atrasado', 'Opções Visualizar Lançar folga ou afastamento'],
          ['JOSE SILVA', '0 de 2 folgas', 'Próximo até 06/12', '', 'Opções Visualizar Lançar folga ou afastamento'],
          ['PEDRO ALVES', '0 de 2 folgas', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
        ],
      )
    end
  end

  context 'when the mechanics and the administrative staff have a fixed Sunday off', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:base_city) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }

    before do
      workshop = create(:job_position, tenant:, name: 'MECÂNICO', area_type: 'mechanic')
      office = create(:job_position, tenant:, name: 'ASSISTENTE ADMINISTRATIVO', area_type: 'administrative')
      road = create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver')
      create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', job_position: office)
      create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', job_position: road)
      create(:employee, tenant:, name: 'PEDRO ALVES', legal_id: '39053344705', job_position: workshop)
      WorkSchedules::FixSundayDaysOffCommand.call(tenant, Date.new(2026, 12, 6))
      login_as(owner, scope: :user)
    end

    scenario 'shows the Sunday off already entered on the schedule of the week' do
      visit work_schedules_path(week: '2026-12-06')

      expect(Employee.count).to eq(3)
      expect(WorkScheduleDay.count).to eq(2)
      expect(html_table_to_rows).to eq(
        [
          ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
          ['ANA PAULA', '1 de 2 folgas', 'Folga neste domingo', '', 'Opções Visualizar Lançar folga ou afastamento'],
          ['JOSE SILVA', '0 de 2 folgas', 'Sem domingo registrado', '', 'Opções Visualizar Lançar folga ou afastamento'],
          ['PEDRO ALVES', '1 de 2 folgas', 'Folga neste domingo', '', 'Opções Visualizar Lançar folga ou afastamento'],
        ],
      )
    end
  end

  context 'when the employees have a fixed weekday off', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:base_city) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }

    before do
      workshop = create(:job_position, tenant:, name: 'MECÂNICO', area_type: 'mechanic', fixed_day_off_type: 'saturday')
      office = create(:job_position, tenant:, name: 'ASSISTENTE ADMINISTRATIVO', area_type: 'administrative')
      create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', job_position: office, fixed_day_off_type: 'wednesday')
      create(:employee, tenant:, name: 'PEDRO ALVES', legal_id: '39053344705', job_position: workshop)
      WorkSchedules::FixSundayDaysOffCommand.call(tenant, Date.new(2026, 12, 6))
      WorkSchedules::FixWeekdayDaysOffCommand.call(tenant, Date.new(2026, 12, 6))
      login_as(owner, scope: :user)
    end

    scenario 'shows the Sunday and the fixed weekday off on the schedule of the week' do
      visit work_schedules_path(week: '2026-12-06')

      expect(Employee.count).to eq(2)
      expect(WorkScheduleDay.order(:date, :id).map { |day| [day.employee.name, day.date, day.kind_type] }).to eq(
        [
          ['ANA PAULA', Date.new(2026, 12, 6), 'day_off'],
          ['PEDRO ALVES', Date.new(2026, 12, 6), 'day_off'],
          ['ANA PAULA', Date.new(2026, 12, 9), 'day_off'],
          ['PEDRO ALVES', Date.new(2026, 12, 12), 'day_off'],
        ],
      )
      expect(html_table_to_rows).to eq(
        [
          ['Nome', 'Folgas na semana', 'Domingo de folga', 'Avisos', 'Ações'],
          ['ANA PAULA', '2 de 2 folgas', 'Folga neste domingo', '', 'Opções Visualizar Lançar folga ou afastamento'],
          ['PEDRO ALVES', '2 de 2 folgas', 'Folga neste domingo', '', 'Opções Visualizar Lançar folga ou afastamento'],
        ],
      )
    end
  end

  context 'when the employees have schedule alerts', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:city) { create(:city, tenant:) }
    let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', gender_type: 'female') }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', gender_type: 'male') }
    let!(:pedro) { create(:employee, tenant:, name: 'PEDRO ALVES', legal_id: '39053344705', gender_type: 'male') }

    before do
      create(:work_schedule_day, employee: ana, date: Date.new(2026, 11, 1), city:)
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 8), city:)
      (26..28).each { |day| create(:work_schedule_day, :leave, employee: ana, date: Date.new(2026, 11, day)) }
      (25..28).each { |day| create(:work_schedule_day, :leave, employee: pedro, date: Date.new(2026, 11, day)) }
      login_as(owner, scope: :user)
    end

    scenario 'counts the employees with each alert of the week' do
      visit work_schedules_path

      expect(Employee.count).to eq(3)
      expect(all('.counter-card').map { |card| card.text.squish }).to eq(
        ['Funcionários com aviso 2', 'Menos de 2 folgas na semana 2', 'Semana em viagem sem folga 0', 'Domingo de folga atrasado 1',
         'Folgas acumuladas após semanas sem folga 0', 'Mais de 30 dias sem folga 0', 'Escala da próxima semana não lançada 0'],
      )
      expect(html_table_to_rows.map { |row| [row.first, row[-2]] }).to eq(
        [
          %w[Nome Avisos],
          ['ANA PAULA', 'Menos de 2 folgasDomingo atrasado'],
          ['JOSE SILVA', ''],
          ['PEDRO ALVES', 'Menos de 2 folgas'],
        ],
      )
    end

    scenario 'filters the employees by alert keeping the counters of the whole week' do
      visit work_schedules_path(alert: %w[sunday_overdue])

      expect(page).to have_css('.page-header', text: 'Semana de 22/11/2026 a 28/11/2026')
      expect(Employee.count).to eq(3)
      expect(all('.counter-card').map { |card| card.text.squish }).to eq(
        ['Funcionários com aviso 2', 'Menos de 2 folgas na semana 2', 'Semana em viagem sem folga 0', 'Domingo de folga atrasado 1',
         'Folgas acumuladas após semanas sem folga 0', 'Mais de 30 dias sem folga 0', 'Escala da próxima semana não lançada 0'],
      )
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'ANA PAULA'])
      expect(page).to have_text('1 registro')

      visit work_schedules_path(alert: %w[any])

      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'ANA PAULA', 'PEDRO ALVES'])
    end

    scenario 'filters the employees with any of the chosen alerts' do
      visit work_schedules_path(alert: %w[sunday_overdue few_days_off])

      expect(Employee.count).to eq(3)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'ANA PAULA', 'PEDRO ALVES'])

      visit work_schedules_path(alert: %w[sunday_overdue trip_week_without_day_off])

      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'ANA PAULA'])
    end

    scenario 'chooses more than one alert in the filters', :js do
      visit work_schedules_path
      find(:link, href: '#filtersModal').click

      within('#alert_select') do
        find('.select2-trigger').click
        find('.select2-option', text: 'Domingo atrasado').click
        find('.select2-option', text: 'Menos de 2 folgas').click

        expect(all('.select2-tag__label').map(&:text)).to eq(['Domingo atrasado', 'Menos de 2 folgas'])
        find('.select2-trigger').click
      end
      click_on 'Aplicar Filtros'

      expect(page).to have_css('td', text: 'PEDRO ALVES')
      expect(Employee.count).to eq(3)
      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['ANA PAULA', 'PEDRO ALVES'])
      expect(page).to have_no_css('td', text: 'JOSE SILVA')
    end

    scenario 'lists the alerts in the PDF export' do
      visit work_schedules_path(format: :pdf)

      text = PDF::Inspector::Text.analyze(page.body).strings.join
      expect(Employee.count).to eq(3)
      expect(text).to include('Avisos', 'Menos de 2 folgas, Domingo atrasado')
    end
  end

  context 'when a driver travels the whole week and another piles up days off', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:city) { create(:city, tenant:) }

    before do
      jose = create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', driver: create(:driver, tenant:, code: 501))
      ana = create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735')
      manifest = create(:atua_manifest, tenant:, trip_started_at: Time.zone.local(2026, 11, 22, 8),
                                        closed_at: Time.zone.local(2026, 11, 28, 18))
      transport_document = create(:atua_transport_document, tenant:, driver_code: 501)
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: transport_document.number)
      create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 10, 25))
      [Date.new(2026, 11, 1), Date.new(2026, 11, 2), *(23..25).map { |day| Date.new(2026, 11, day) }].each do |date|
        create(:work_schedule_day, employee: ana, date:, city:)
      end
      login_as(owner, scope: :user)
    end

    scenario 'shows the trip week and the accumulated days off alerts' do
      visit work_schedules_path

      expect(Employee.count).to eq(2)
      expect(all('.counter-card').map { |card| card.text.squish }).to eq(
        ['Funcionários com aviso 2', 'Menos de 2 folgas na semana 0', 'Semana em viagem sem folga 1', 'Domingo de folga atrasado 0',
         'Folgas acumuladas após semanas sem folga 1', 'Mais de 30 dias sem folga 1', 'Escala da próxima semana não lançada 0'],
      )
      expect(html_table_to_rows.map { |row| [row.first, row[-2]] }).to eq(
        [
          %w[Nome Avisos],
          ['ANA PAULA', 'Folgas acumuladas'],
          ['JOSE SILVA', 'Semana em viagem sem folgaMais de 30 dias sem folga'],
        ],
      )
    end

    scenario 'filters the drivers on a trip week without a day off' do
      visit work_schedules_path(alert: %w[trip_week_without_day_off])

      expect(Employee.count).to eq(2)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'JOSE SILVA'])
    end
  end

  context 'when an employee is more than 30 days without a day off', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:city) { create(:city, tenant:, name: 'Cubatão', state: 'SP') }
    let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735') }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725') }

    before do
      create(:work_schedule_day, employee: ana, date: Date.new(2026, 10, 26), city:)
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 10, 24), city:)
      create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, 20))
      login_as(owner, scope: :user)
    end

    scenario 'warns about the employee and counts it' do
      visit work_schedules_path

      expect(Employee.count).to eq(2)
      expect(WorkScheduleDay.count).to eq(3)
      expect(all('.counter-card').map { |card| card.text.squish }).to include('Mais de 30 dias sem folga 1')
      expect(html_table_to_rows.map { |row| [row.first, row[-2]] }).to eq(
        [
          %w[Nome Avisos],
          ['ANA PAULA', ''],
          ['JOSE SILVA', 'Mais de 30 dias sem folga'],
        ],
      )
      expect(page).to have_css('.badge.bg-warning-subtle', text: 'Mais de 30 dias sem folga')
    end

    scenario 'filters the employees more than 30 days without a day off' do
      visit work_schedules_path(alert: %w[long_without_day_off])

      expect(Employee.count).to eq(2)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'JOSE SILVA'])
    end

    scenario 'shows the days without a day off of the employee' do
      visit work_schedule_path(jose, week: '2026-11-22')

      expect(dl_to_hash('#work_schedule_summary')).to eq(
        'Empresa' => 'TransJR', 'Folgas na semana' => '0 de 2 folgas', 'Dias sem folga' => '32 dias (última folga em 24/10/2026)',
        'Domingo de folga' => 'Sem domingo registrado', 'Avisos' => 'Mais de 30 dias sem folga'
      )

      visit work_schedule_path(ana, week: '2026-11-22')

      expect(dl_to_hash('#work_schedule_summary')).to eq(
        'Empresa' => 'TransJR', 'Folgas na semana' => '0 de 2 folgas', 'Dias sem folga' => '30 dias (última folga em 26/10/2026)',
        'Domingo de folga' => 'Sem domingo registrado', 'Avisos' => '-'
      )
    end

    scenario 'lists the alert in the PDF export' do
      visit work_schedules_path(format: :pdf)

      text = PDF::Inspector::Text.analyze(page.body).strings.join
      expect(Employee.count).to eq(2)
      expect(text).to include('Mais de 30 dias sem folga')
    end
  end

  context 'when an employee is more than 30 days without a day off on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA') }

    before do
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 10, 20))
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'shows the alert on the card of the employee' do
      visit work_schedules_path

      expect(Employee.count).to eq(1)
      within("#card_employee_#{jose.id}") do
        expect(page).to have_text('JOSE SILVA')
        expect(page).to have_text('Mais de 30 dias sem folga')
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when it is Thursday and the next week is not entered for everyone', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:city) { create(:city, tenant:) }

    before do
      ana = create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735')
      create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725')
      create(:work_schedule_day, employee: ana, date: Date.new(2026, 11, 30), city:)
      create(:work_schedule_day, employee: ana, date: Date.new(2026, 12, 1), city:)
      login_as(owner, scope: :user)
    end

    scenario 'warns about the employees without the days off of next week' do
      travel_to(Time.zone.local(2026, 11, 26, 10))

      visit work_schedules_path

      expect(Employee.count).to eq(2)
      expect(all('.counter-card').map { |card| card.text.squish }.last).to eq('Escala da próxima semana não lançada 1')
      expect(html_table_to_rows.map { |row| [row.first, row[-2]] }).to eq(
        [
          %w[Nome Avisos],
          ['ANA PAULA', ''],
          ['JOSE SILVA', 'Próxima semana não lançada'],
        ],
      )

      visit work_schedules_path(alert: %w[next_week_missing])

      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'JOSE SILVA'])

      click_on 'Próxima semana'

      expect(page).to have_css('.page-header', text: 'Semana de 29/11/2026 a 05/12/2026')
      expect(page).to have_text('Nenhum registro encontrado')
    end
  end

  context 'when the owner is signed in on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA') }

    before do
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 25))
      (26..28).each { |day| create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, day)) }
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'shows a card per employee instead of the table' do
      visit work_schedules_path

      within("#card_employee_#{jose.id}") do
        expect(page).to have_text('JOSE SILVA')
        expect(page).to have_text('1 de 2 folgas')
        expect(page).to have_text('Sem domingo registrado')
        expect(page).to have_text('Menos de 2 folgas')
        expect(page).to have_no_text('Afastamento')
      end
      expect(page).to have_no_css('#work_schedule_table')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'shows the days of the employee on the phone' do
      visit work_schedules_path
      within("#card_employee_#{jose.id}") { click_on 'JOSE SILVA' }

      expect(page).to have_current_path(work_schedule_path(jose, week: '2026-11-22'))
      expect(page).to have_css('#work_schedule_days li', count: 7)
      expect(page).to have_css('#work_schedule_days li', text: %r{25/11/2026 \(quarta-feira\)\s*Folga})
      expect(page).to have_css('#work_schedule_days li', text: %r{26/11/2026 \(quinta-feira\)\s*Afastamento})
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when a user without access to the schedule is signed in', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: hr_resource, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'does not see the schedule' do
      visit work_schedules_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_css('#work_schedule_table')
    end
  end
end
