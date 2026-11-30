require 'rails_helper'

describe 'Logistics absences' do
  let!(:tenant) { create(:tenant) }
  let!(:resource) { create(:resource, name: 'Folgas e férias (logística)', slug: 'logistics_absences', writable: false) }
  let!(:driver_position) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
  let!(:office_position) { create(:job_position, tenant:, name: 'ASSISTENTE ADMINISTRATIVO', area_type: 'administrative') }

  around { |example| travel_to(Time.zone.local(2026, 11, 24, 10)) { example.run } }

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects to the login screen' do
      visit logistics_absences_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the HR flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the screen nor show it on the menu' do
      visit root_path

      expect(page).to have_css('.sidebar-desktop')
      expect(page).to have_no_link('Férias e afastamentos')

      visit logistics_absences_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when drivers and office staff are out', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:jose) do
      create(:employee, tenant:, name: 'JOSE SILVA', nickname: 'ZÉ', legal_id: '52998224725', admitted_on: Date.new(2024, 3, 10),
                        job_position: driver_position)
    end
    let!(:pedro) { create(:employee, tenant:, name: 'PEDRO ALVES', legal_id: '39053344705', job_position: driver_position) }
    let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', admitted_on: Date.new(2024, 3, 10), job_position: office_position) }

    before do
      create(:vacation, employee: jose, start_on: Date.new(2026, 11, 2), end_on: Date.new(2026, 11, 21))
      create(:work_schedule_day, :leave, employee: pedro, date: Date.new(2026, 11, 10))
      create(:work_schedule_day, :leave, employee: pedro, date: Date.new(2026, 11, 11))
      create(:vacation, employee: ana, start_on: Date.new(2026, 11, 16), end_on: Date.new(2026, 11, 30))
      create(:vacation, employee: jose, start_on: Date.new(2027, 1, 4), end_on: Date.new(2027, 1, 13))
      stranger = create(:employee, tenant: create(:tenant), name: 'MOTORISTA DE OUTRA', admitted_on: Date.new(2024, 3, 10),
                                   job_position: create(:job_position, area_type: 'driver'))
      create(:vacation, employee: stranger, start_on: Date.new(2026, 11, 2), end_on: Date.new(2026, 11, 21))
      login_as(owner, scope: :user)
    end

    scenario 'shows the drivers out in the month from the logistics menu' do
      visit root_path
      within('.sidebar-desktop') do
        click_on 'Logística'
        click_on 'Férias e afastamentos'
      end

      expect(page).to have_current_path(logistics_absences_path)
      expect(page).to have_css('.page-header', text: 'Novembro de 2026')
      expect(Vacation.count).to eq(4)
      expect(WorkScheduleDay.count).to eq(2)
      expect(page).to have_css('.card', text: "Funcionários fora no mês\n2")
      within('#absence_calendar') do
        expect(page).to have_css('.absence-calendar-cell', text: /\A10\nZÉ\s*PEDRO ALVES\z/)
      end
      expect(html_table_to_rows).to eq(
        [
          ['Funcionário', 'Motivo', 'Período', 'Dias no mês'],
          ['JOSE SILVA', 'Férias', '02/11/2026 a 21/11/2026', '20'],
          ['PEDRO ALVES', 'Afastamento (Atestado médico)', '10/11/2026 a 11/11/2026', '2'],
        ],
      )
      expect(html_table_to_rows(table: find_by_id('upcoming_absences'))).to eq(
        [
          ['Funcionário', 'Motivo', 'Período', 'Dias'],
          ['JOSE SILVA', 'Férias', '04/01/2027 a 13/01/2027', '10'],
        ],
      )
      expect(page).to have_no_text('ANA PAULA')
      expect(page).to have_no_text('MOTORISTA DE OUTRA')
    end

    scenario 'shows every area when the filter is set to all' do
      visit logistics_absences_path
      select 'Todos', from: 'Função'
      click_on 'Aplicar Filtros'

      expect(Vacation.count).to eq(4)
      expect(WorkScheduleDay.count).to eq(2)
      expect(html_table_to_rows.map(&:first)).to eq(['Funcionário', 'JOSE SILVA', 'PEDRO ALVES', 'ANA PAULA'])
    end

    scenario 'shows no absence for an unknown area' do
      visit logistics_absences_path(area_type: 'pilot')

      expect(Vacation.count).to eq(4)
      expect(page).to have_css('.card', text: "Funcionários fora no mês\n0")
      expect(page).to have_text('Nenhum registro encontrado')
    end

    scenario 'moves between the months keeping the area filter' do
      visit logistics_absences_path(area_type: 'administrative')
      click_on 'Próximo mês'

      expect(page).to have_css('.page-header', text: 'Dezembro de 2026')
      expect(page).to have_text('Nenhum registro encontrado')

      click_on 'Mês anterior'

      expect(Vacation.count).to eq(4)
      expect(html_table_to_rows.map(&:first)).to eq(['Funcionário', 'ANA PAULA'])
    end
  end

  context 'when a logistics user with read access is signed in', flipper: :hr do
    let!(:user) { create(:user, tenant:, name: 'Lucas Logística') }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', admitted_on: Date.new(2024, 3, 10), job_position: driver_position) }

    before do
      create(:access, user:, resource:, reads: true)
      create(:vacation, employee: jose, start_on: Date.new(2026, 11, 2), end_on: Date.new(2026, 11, 21))
      login_as(user, scope: :user)
    end

    scenario 'sees the absences without the HR menu' do
      visit logistics_absences_path

      expect(Vacation.count).to eq(1)
      expect(html_table_to_rows.map(&:first)).to eq(['Funcionário', 'JOSE SILVA'])
      expect(page).to have_no_link('Lançar férias')
    end
  end

  context 'when a user without access to the screen is signed in', flipper: :hr do
    let!(:user) { create(:user, tenant:) }

    before { login_as(user, scope: :user) }

    scenario 'does not open the screen' do
      visit logistics_absences_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end
  end

  context 'when the screen is opened on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', admitted_on: Date.new(2024, 3, 10), job_position: driver_position) }

    before do
      create(:vacation, employee: jose, start_on: Date.new(2026, 11, 2), end_on: Date.new(2026, 11, 3))
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'lists the days with someone out instead of the calendar' do
      visit logistics_absences_path

      expect(Vacation.count).to eq(1)
      expect(page).to have_no_css('#absence_calendar')
      expect(all('#absence_day_list li').map { |item| item.text.squish }).to eq(
        ['02/11/2026 (segunda-feira) JOSE SILVA', '03/11/2026 (terça-feira) JOSE SILVA'],
      )
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
