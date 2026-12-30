require 'rails_helper'

describe 'Logistics work schedules' do
  let!(:tenant) { create(:tenant) }
  let!(:resource) { create(:resource, name: 'Folgas e férias (logística)', slug: 'logistics_absences', writable: false) }
  let!(:hr_resource) { create(:resource, name: 'Módulo de RH', slug: 'hr', writable: false) }
  let!(:driver_position) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
  let!(:office_position) { create(:job_position, tenant:, name: 'ASSISTENTE ADMINISTRATIVO', area_type: 'administrative') }

  around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects to the login screen' do
      visit logistics_work_schedules_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the HR flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the screen nor show it on the menu' do
      visit root_path

      expect(page).to have_css('.sidebar-desktop')
      expect(page).to have_no_link('Folgas da semana')

      visit logistics_work_schedules_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when the employees have days off, vacations and leaves in the week', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:base_city) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', job_position: driver_position) }
    let!(:maria) do
      create(:employee, tenant:, name: 'MARIA LIMA', legal_id: '11144477735', admitted_on: Date.new(2025, 1, 5),
                        job_position: driver_position)
    end
    let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '39053344705', job_position: office_position) }

    before do
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 22), city: base_city)
      create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, 27))
      create(:vacation, employee: maria, start_on: Date.new(2026, 11, 25), end_on: Date.new(2026, 12, 14))
      create(:work_schedule_day, employee: ana, date: Date.new(2026, 11, 23))
      create(:employee, tenant: create(:tenant), name: 'MOTORISTA DE OUTRA', job_position: create(:job_position, area_type: 'driver'))
      login_as(owner, scope: :user)
    end

    context 'when the leave has a medical certificate attached' do
      let(:leave) { jose.work_schedule_days.leave.sole }
      let!(:item) do
        create(:gallery_item, folder: Gallery::FolderForCommand.call(MedicalCertificates::FindOrCreateCommand.call(leave)))
      end

      scenario 'shows the leave without the file nor a sign of it' do
        visit logistics_work_schedules_path(week: '2026-11-22')

        expect(page).to have_css("#employee_#{jose.id}", text: 'Afastamento')
        expect(page).to have_no_text('Atestado anexado')

        visit "/work_schedule_days/#{leave.id}/attachments/#{item.id}"

        expect(page.status_code).to eq(404)
      end
    end

    scenario 'shows the week of the drivers from the logistics menu' do
      visit root_path
      within('.sidebar-desktop') do
        click_on 'Logística'
        click_on 'Folgas da semana'
      end

      expect(page).to have_current_path(logistics_work_schedules_path)
      expect(page).to have_css('.page-header', text: 'Semana de 22/11/2026 a 28/11/2026')
      expect(Employee.count).to eq(4)
      expect(html_table_to_rows).to eq(
        [
          ['Nome', 'dom 22/11', 'seg 23/11', 'ter 24/11', 'qua 25/11', 'qui 26/11', 'sex 27/11', 'sáb 28/11', 'Folgas na semana'],
          ['JOSE SILVA', 'Folga na baseIpatinga/MG', 'Trabalho', 'Trabalho', 'Trabalho', 'Trabalho', 'AfastamentoAtestado médico', 'Trabalho',
           '1 de 2 folgas'],
          ['MARIA LIMA', 'Trabalho', 'Trabalho', 'Trabalho', 'Férias', 'Férias', 'Férias', 'Férias', '2 de 2 folgas (férias)'],
        ],
      )
      expect(page).to have_no_text('ANA PAULA')
      expect(page).to have_no_text('MOTORISTA DE OUTRA')
    end

    scenario 'shows every area when the filter is cleared to all' do
      visit logistics_work_schedules_path
      select 'Todos', from: 'Função'
      click_on 'Aplicar Filtros'

      expect(Employee.count).to eq(4)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'ANA PAULA', 'JOSE SILVA', 'MARIA LIMA'])
    end

    scenario 'shows no employee for an unknown area' do
      visit logistics_work_schedules_path(area_type: 'pilot')

      expect(Employee.count).to eq(4)
      expect(page).to have_text('Nenhum registro encontrado')
    end

    scenario 'moves between the weeks keeping the filters' do
      visit logistics_work_schedules_path(name: 'MARIA')
      click_on 'Próxima semana'

      expect(page).to have_css('.page-header', text: 'Semana de 29/11/2026 a 05/12/2026')
      expect(Employee.count).to eq(4)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'MARIA LIMA'])
      expect(html_table_to_rows.last[1]).to eq('Férias')
    end
  end

  context 'when a logistics user with read access is signed in', flipper: :hr do
    let!(:user) { create(:user, tenant:, name: 'Lucas Logística') }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', job_position: driver_position) }

    before do
      create(:access, user:, resource:, reads: true)
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 24))
      login_as(user, scope: :user)
    end

    scenario 'sees the week without the HR actions' do
      visit logistics_work_schedules_path

      expect(Employee.count).to eq(1)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'JOSE SILVA'])
      expect(page).to have_no_link('JOSE SILVA')
      expect(page).to have_no_link('Lançar folga')
      expect(page).to have_no_link('Visualizar')
    end

    scenario 'still cannot enter the HR module', :hr do
      visit work_schedules_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when a user without access to the screen is signed in', flipper: :hr do
    let!(:user) { create(:user, tenant:) }

    before { login_as(user, scope: :user) }

    scenario 'does not show the menu nor open the screen' do
      visit root_path

      expect(page).to have_css('.sidebar-desktop')
      expect(page).to have_no_link('Logística')

      visit logistics_work_schedules_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end
  end

  context 'when the screen is opened on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', job_position: driver_position) }

    before do
      create(:work_schedule_day, employee: jose, date: Date.new(2026, 11, 24))
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'shows a card with the days of each driver' do
      visit logistics_work_schedules_path

      expect(Employee.count).to eq(1)
      within("#card_employee_#{jose.id}") do
        expect(page).to have_text('JOSE SILVA')
        expect(page).to have_text('1 de 2 folgas')
        expect(page).to have_text("24/11/2026 (terça-feira)\nFolga")
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
