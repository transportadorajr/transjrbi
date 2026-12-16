require 'rails_helper'

describe 'Driver availability' do
  let!(:tenant) { create(:tenant) }
  let!(:resource) { create(:resource, name: 'Disponibilidade de motoristas', slug: 'driver_availability', writable: false) }
  let!(:driver_position) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }

  around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

  def create_driver(name, code, **attributes)
    create(:employee, tenant:, name:, legal_id: nil, job_position: driver_position, driver: create(:driver, tenant:, code:), **attributes)
  end

  def create_trip(driver_code, **attributes)
    manifest = create(:atua_manifest, tenant:, **attributes)
    document = create(:atua_transport_document, tenant:, driver_code:)
    create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                    origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Foz do Iguaçu', destination_state: 'PR')
    manifest
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen' do
      visit logistics_driver_availabilities_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the HR flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:driver) { create_driver('ANA LIVRE', 501) }

    before { login_as(owner, scope: :user) }

    scenario 'opens the screen from the menu without the HR screens' do
      visit root_path

      expect(page).to have_css('.sidebar-desktop')
      expect(page).to have_no_link('Folgas da semana')
      expect(page).to have_no_link('Férias e afastamentos')

      click_on 'Disponibilidade de motoristas', match: :first

      expect(page).to have_current_path(logistics_driver_availabilities_path)
      expect(Employee.count).to eq(1)
      expect(html_table_to_rows).to eq([['Nome', 'Situação', 'Detalhe', 'Tempo de viagem', 'Ações'], ['ANA LIVRE', 'Disponível', 'Sem viagem encerrada', '-', '']])
    end
  end

  context 'when the drivers are in every situation' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:manifests_resource) { create(:resource, name: 'Manifestos', slug: 'manifests', writable: false) }
    let!(:base_city) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }
    let!(:traveling) { create_driver('ANA VIAGEM', 501) }
    let!(:resting) { create_driver('BRUNO FOLGA', 502) }
    let!(:sick) { create_driver('CARLA AFASTADA', 503) }
    let!(:on_vacation) { create_driver('DANIEL FERIAS', 504, admitted_on: Date.new(2025, 1, 5)) }
    let!(:free) { create_driver('EVA LIVRE', 505, company_type: 'mme') }
    let!(:trip) { create_trip(501, number: '40801', plate: 'RHJ4E07', trip_started_at: Time.zone.local(2026, 11, 23, 8), closed_at: nil) }

    before do
      create(:work_schedule_day, employee: resting, date: Date.new(2026, 11, 25), city: base_city)
      create_trip(502, trip_started_at: Time.zone.local(2026, 11, 23, 8), closed_at: nil)
      create(:work_schedule_day, :leave, employee: sick, date: Date.new(2026, 11, 25))
      create(:vacation, employee: on_vacation, start_on: Date.new(2026, 11, 20), end_on: Date.new(2026, 12, 9))
      create_trip(505, trip_started_at: Time.zone.local(2026, 11, 18, 8), closed_at: Time.zone.local(2026, 11, 21, 17))
      create_trip(777, trip_started_at: Time.zone.local(2026, 11, 24, 8), closed_at: nil)
      create(:employee, tenant:, name: 'FABIO ESCRITORIO', legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'administrative'))
      create(:employee, tenant: create(:tenant), name: 'MOTORISTA DE OUTRA', legal_id: nil, job_position: create(:job_position, area_type: 'driver'))
      login_as(owner, scope: :user)
    end

    scenario 'shows the situation of each active driver from the logistics menu' do
      visit root_path
      within('.sidebar-desktop') do
        click_on 'Logística'
        click_on 'Disponibilidade de motoristas'
      end

      expect(page).to have_current_path(logistics_driver_availabilities_path)
      expect(page).to have_css('.page-header', text: 'Situação dos motoristas ativos em 25/11/2026')
      expect(Employee.count).to eq(7)
      expect(html_table_to_rows).to eq(
        [
          ['Nome', 'Situação', 'Detalhe', 'Tempo de viagem', 'Ações'],
          ['ANA VIAGEM', 'Em viagem', 'MDF-e 40801 · RHJ4E07 · Ipatinga/MG → Foz do Iguaçu/PR', 'Em andamento há 2 dias e 2 horas', ''],
          ['BRUNO FOLGA', 'FolgaMDF-e em aberto', 'Folga em Ipatinga/MG', '-', ''],
          ['CARLA AFASTADA', 'Afastamento', 'Atestado médico', '-', ''],
          ['DANIEL FERIAS', 'Férias', 'Retorna em 10/12/2026', '-', ''],
          ['EVA LIVRE', 'Disponível', 'Última viagem encerrada em 21/11/2026', '-', ''],
        ],
      )
      expect(page).to have_css('.counter-card', text: "Motoristas\n5")
      expect(page).to have_css('.counter-card', text: "Disponíveis\n1")
      expect(page).to have_css('.counter-card', text: "Em viagem\n1")
      expect(page).to have_link('Ver MDF-e', href: manifest_path(trip, return_to: logistics_driver_availabilities_path))
      expect(page).to have_text('1 motorista em viagem não tem cadastro de funcionário e não aparece na lista.')
    end

    scenario 'opens the MDF-e of a driver on a trip' do
      visit logistics_driver_availabilities_path
      within("#employee_#{traveling.id}") { click_on 'Ver MDF-e' }

      expect(page).to have_current_path(manifest_path(trip), ignore_query: true)
    end

    scenario 'filters the drivers by situation keeping the counters of every driver' do
      visit logistics_driver_availabilities_path
      select 'Disponível', from: 'Situação'
      click_on 'Aplicar Filtros'

      expect(Employee.count).to eq(7)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'EVA LIVRE'])
      expect(page).to have_css('.counter-card', text: "Motoristas\n5")
    end

    scenario 'filters the drivers by company type' do
      visit logistics_driver_availabilities_path(company_type: 'mme')

      expect(Employee.count).to eq(7)
      expect(html_table_to_rows.map(&:first)).to eq(['Nome', 'EVA LIVRE'])
    end

    scenario 'shows the situation of another date' do
      visit logistics_driver_availabilities_path
      fill_in 'Data', with: '2026-11-19'
      click_on 'Aplicar Filtros'

      expect(page).to have_css('.page-header', text: 'Situação dos motoristas ativos em 19/11/2026')
      expect(Employee.count).to eq(7)
      expect(html_table_to_rows.map { |row| row.first(2) }).to eq(
        [['Nome', 'Situação'], ['ANA VIAGEM', 'Disponível'], ['BRUNO FOLGA', 'Disponível'], ['CARLA AFASTADA', 'Disponível'],
         ['DANIEL FERIAS', 'Disponível'], ['EVA LIVRE', 'Em viagem']],
      )
    end

    scenario 'exports the drivers to Excel', :xlsx_service do
      visit logistics_driver_availabilities_path(status: 'trip', format: :xlsx)

      expect(page.response_headers['Content-Disposition']).to include('attachment')
      expect(downloaded_xlsx_rows).to eq(
        [
          ['Nome', 'Empresa', 'Situação', 'Detalhe', 'Placa', 'Início da viagem'],
          ['ANA VIAGEM', 'TransJR', 'Em viagem', 'MDF-e 40801 · RHJ4E07 · Ipatinga/MG → Foz do Iguaçu/PR', 'RHJ4E07',
           DateTime.new(2026, 11, 23, 8)],
        ],
      )
    end
  end

  context 'when there are more drivers than one page' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      11.times { |index| create_driver(format('MOTORISTA %02d', index + 1), 600 + index) }
      login_as(owner, scope: :user)
    end

    scenario 'paginates the drivers keeping the filters' do
      visit logistics_driver_availabilities_path(status: 'available')
      click_on '2', match: :first

      expect(Employee.count).to eq(11)
      expect(page).to have_current_path(logistics_driver_availabilities_path(status: 'available', page: 2))
      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['MOTORISTA 11'])
    end
  end

  context 'when a logistics user without access to the screen is signed in' do
    let!(:user) { create(:user, tenant:) }

    before { login_as(user, scope: :user) }

    scenario 'does not show the menu nor open the screen' do
      visit root_path

      expect(page).to have_css('.sidebar-desktop')
      expect(page).to have_no_link('Disponibilidade de motoristas')

      visit logistics_driver_availabilities_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end
  end

  context 'when a user with read access is signed in' do
    let!(:user) { create(:user, tenant:) }

    before do
      create(:access, user:, resource:, reads: true)
      create_driver('ANA VIAGEM', 501)
      create_trip(501, trip_started_at: Time.zone.local(2026, 11, 23, 8), closed_at: nil)
      login_as(user, scope: :user)
    end

    scenario 'sees the drivers without the link to the MDF-e' do
      visit logistics_driver_availabilities_path

      expect(Employee.count).to eq(1)
      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['ANA VIAGEM'])
      expect(page).to have_no_link('Ver MDF-e')
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      create_driver('ANA VIAGEM', 501)
      create_trip(501, trip_started_at: Time.zone.local(2026, 11, 23, 8), closed_at: nil)
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'keeps only the essential columns without horizontal scroll' do
      visit logistics_driver_availabilities_path

      expect(page).to have_css('#driver_availability_table td', text: 'Em viagem')
      expect(page).to have_no_css('#driver_availability_table th', text: 'Detalhe')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
