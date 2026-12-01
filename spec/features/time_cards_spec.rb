require 'rails_helper'

describe 'Time cards', :hr do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:hr_resource) { create(:resource, name: 'Módulo de RH', slug: 'hr', writable: false) }
  let!(:resource) { create(:resource, name: 'Cartão ponto', slug: 'time_cards') }
  let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', registration: '8', company_type: 'mm_espinola') }
  let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', company_type: 'mme') }

  around { |example| travel_to(Time.zone.local(2026, 12, 1, 10)) { example.run } }

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects the listing to the login screen' do
      visit time_cards_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are time cards' do
      let!(:jose_card) do
        create(:time_card, employee: jose, normal_minutes: 6933, absence_minutes: 747, overtime_50_minutes: 2212, night_minutes: 11)
      end
      let!(:ana_card) { create(:time_card, employee: ana, normal_minutes: 9600, overtime_50_minutes: 120, overtime_100_minutes: 60) }
      let!(:jose_october_card) { create(:time_card, employee: jose, start_on: Date.new(2026, 10, 1), overtime_50_minutes: 30) }

      before do
        create(:time_card_day, time_card: jose_card, date: Date.new(2026, 11, 3), punches: %w[08:15 12:10 13:27 21:07], normal_minutes: 480,
                               overtime_50_minutes: 215)
        create(:time_card_day, time_card: jose_card, date: Date.new(2026, 11, 9), status_type: 'absence', absence_minutes: 480)
        create(:time_card_day, time_card: jose_card, date: Date.new(2026, 11, 16), punches: %w[08:20 12:04 13:30 19:08],
                               manual_punches: %w[13:30], normal_minutes: 480, overtime_50_minutes: 82)
        create(:time_card_day, time_card: jose_card, date: Date.new(2026, 11, 18), status_type: 'medical_certificate',
                               punches: %w[13:32 18:00], overtime_50_minutes: 268)
        stranger = create(:employee, tenant: other_tenant, name: 'FUNCIONÁRIO DE OUTRA')
        create(:time_card, employee: stranger)
      end

      scenario 'lists the time cards of the latest month from the HR menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Ausências'
          click_on 'Cartão ponto'
        end

        expect(page).to have_current_path(time_cards_path)
        expect(page).to have_text('Horas normais, faltas e horas extras de novembro de 2026')
        expect(TimeCard.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Funcionário', 'Período', 'Horas normais', 'Faltas', 'Extras 50%', 'Extras 100%', 'Adicional noturno', 'Ações'],
            ['ANA PAULA', '01/11/2026 a 30/11/2026', '160:00', '00:00', '02:00', '01:00', '00:00', ''],
            ['JOSE SILVA', '01/11/2026 a 30/11/2026', '115:33', '12:27', '36:52', '00:00', '00:11', ''],
          ],
        )
        expect(page.all('.counter-card').map { |card| card.text.squish }).to eq(['Funcionários 2'])
        expect(dl_to_hash('#time_cards_totals')).to eq(
          'Horas normais' => '275:33', 'Faltas' => '12:27', 'Extras 50%' => '38:52', 'Extras 100%' => '01:00', 'Adicional noturno' => '00:11',
        )
        expect(page).to have_link('Importar Cartão Ponto')
        expect(page).to have_no_text('FUNCIONÁRIO DE OUTRA')
      end

      scenario 'filters the time cards by month, employee and company' do
        visit time_cards_path(month: '2026-10')

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['JOSE SILVA'])
        expect(page).to have_text('Horas normais, faltas e horas extras de outubro de 2026')

        visit time_cards_path(month: '2026-11', name: 'ana')

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['ANA PAULA'])

        visit time_cards_path(month: '2026-11', company_type: 'mm_espinola')

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['JOSE SILVA'])
        expect(page.all('.counter-card').map { |card| card.text.squish }).to eq(['Funcionários 1'])
        expect(dl_to_hash('#time_cards_totals')).to eq(
          'Horas normais' => '115:33', 'Faltas' => '12:27', 'Extras 50%' => '36:52', 'Extras 100%' => '00:00', 'Adicional noturno' => '00:11',
        )
      end

      scenario 'sorts the time cards by the employee name' do
        visit time_cards_path
        within('thead') { click_on 'Funcionário' }

        expect(page).to have_current_path(time_cards_path(sort: :employee_name, direction: :asc))
        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['ANA PAULA', 'JOSE SILVA'])

        within('thead') { click_on 'Funcionário' }

        expect(page).to have_current_path(time_cards_path(sort: :employee_name, direction: :desc))
        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['JOSE SILVA', 'ANA PAULA'])
      end

      scenario 'does not sort the time cards by the hours' do
        visit time_cards_path(sort: :overtime_50_minutes, direction: :desc)

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['ANA PAULA', 'JOSE SILVA'])
        within('thead') { expect(page).to have_no_link('Extras 50%') }
      end

      scenario 'shows the days of the time card of an employee' do
        visit time_cards_path
        click_on 'JOSE SILVA'

        expect(page).to have_current_path(time_card_path(jose_card))
        expect(TimeCardDay.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Data', 'Situação', 'Marcações', 'Horas normais', 'Faltas', 'Extras 50%', 'Extras 100%', 'Adicional noturno'],
            ['ter 03/11', 'Trabalhado', '08:15 – 12:10 13:27 – 21:07', '08:00', '-', '03:35', '-', '-'],
            ['seg 09/11', 'Falta', '-', '-', '08:00', '-', '-', '-'],
            ['seg 16/11', 'Trabalhado', '08:20 – 12:04 13:30* – 19:08', '08:00', '-', '01:22', '-', '-'],
            ['qua 18/11', 'Atestado', '13:32 – 18:00', '-', '-', '04:28', '-', '-'],
          ],
        )
        expect(dl_to_hash('#time_card_totals')).to eq(
          'Período' => '01/11/2026 a 30/11/2026', 'Horas normais' => '115:33', 'Faltas' => '12:27', 'Extras 50%' => '36:52', 'Extras 100%' => '00:00', 'Adicional noturno' => '00:11',
        )

        click_on 'Voltar para o cartão ponto'

        expect(page).to have_current_path(time_cards_path(month: '2026-11'))
      end

      scenario 'does not open the time card of another tenant' do
        visit time_card_path(TimeCard.find_by!(tenant: other_tenant))

        expect(page.status_code).to eq(404)
      end

      scenario 'exports the time cards of the month to PDF' do
        visit time_cards_path(format: :pdf)

        text = PDF::Inspector::Text.analyze(page.body).strings.join
        expect(page.response_headers['Content-Type']).to include('application/pdf')
        expect(text).to include('Relatório de Cartão Ponto', 'novembro de 2026', 'ANA PAULA', 'JOSE SILVA', '115:33', '36:52')
        expect(text).not_to include('FUNCIONÁRIO DE OUTRA')
      end

      scenario 'exports the time card of an employee to PDF' do
        visit time_card_path(jose_card, format: :pdf)

        text = PDF::Inspector::Text.analyze(page.body).strings.join
        expect(page.response_headers['Content-Type']).to include('application/pdf')
        expect(text).to include('Relatório de Cartão Ponto - JOSE SILVA', '01/11/2026 a 30/11/2026', '08:20 12:04 13:30* 19:08', 'Atestado', '115:33')
      end

      scenario 'exports the time cards of the month to Excel', :xlsx_service, flipper: { hr: :tenant } do
        visit time_cards_path(name: 'jose')
        click_on 'Exportar Excel'

        expect(page.response_headers['Content-Disposition']).to include('attachment', "cartao-ponto-#{Date.current.iso8601}.xlsx")
        expect(downloaded_xlsx_rows.map { |row| row.first(3) + row.last(6) }).to eq(
          [
            ['Funcionário', 'Período', 'Fim do período', 'Empresa', 'Horas normais', 'Faltas', 'Extras 50%', 'Extras 100%', 'Adicional noturno'],
            ['JOSE SILVA', Date.new(2026, 11, 1), Date.new(2026, 11, 30), 'MM Espinola', '115:33', '12:27', '36:52', '00:00', '00:11'],
          ],
        )
      end

      scenario 'exports the time card of an employee to Excel', :xlsx_service, flipper: { hr: :tenant } do
        visit time_card_path(jose_card)
        click_on 'Exportar Excel'

        expect(page.response_headers['Content-Disposition']).to include('attachment', "cartao-ponto-#{Date.current.iso8601}.xlsx")
        expect(downloaded_xlsx_rows.map { |row| row.first(4) + row.last(5) }).to eq(
          [
            ['Data', 'Situação', 'Marcações', 'Marcações manuais', 'Horas normais', 'Faltas', 'Extras 50%', 'Extras 100%', 'Adicional noturno'],
            [Date.new(2026, 11, 3), 'Trabalhado', '08:15, 12:10, 13:27, 21:07', nil, '08:00', '00:00', '03:35', '00:00', '00:00'],
            [Date.new(2026, 11, 9), 'Falta', nil, nil, '00:00', '08:00', '00:00', '00:00', '00:00'],
            [Date.new(2026, 11, 16), 'Trabalhado', '08:20, 12:04, 13:30, 19:08', '13:30', '08:00', '00:00', '01:22', '00:00', '00:00'],
            [Date.new(2026, 11, 18), 'Atestado', '13:32, 18:00', nil, '00:00', '00:00', '04:28', '00:00', '00:00'],
          ],
        )
      end
    end

    context 'when there are no time cards' do
      scenario 'shows the empty listing of the current month' do
        visit time_cards_path

        expect(TimeCard.count).to eq(0)
        expect(page).to have_text('Horas normais, faltas e horas extras de dezembro de 2026')
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when importing the time cards from Secullum' do
      let(:days) do
        [
          ['03/11/2026 - Ter', '08:15', '12:10', '13:27', '21:07', '08:00', nil, '03:35'],
          ['09/11/2026 - Seg', 'FALTA', 'FALTA', nil, nil, nil, '08:00'],
          ['14/11/2026 - Sáb', 'FOLGA', 'FOLGA', 'FOLGA', 'FOLGA'],
        ]
      end

      scenario 'imports the time card of each employee and reports the unknown ones' do
        path = secullum_time_card_file({ name: 'JOSE SILVA', legal_id: '529.982.247-25', registration: '8', days:,
                                         totals: ['08:00', '08:00', '03:35', '00:00', '00:00'] },
                                       { name: 'PEDRO SOUZA', legal_id: '390.533.447-05', days: })

        visit time_cards_path
        within('#timeCardImportModal') do
          expect(page).to have_text('Envie o cartão ponto exportado do Secullum em Excel.')
          attach_file 'Arquivos do cartão ponto', path
          expect { click_on 'Importar' }.to change(TimeCard, :count).by(1).and change(TimeCardDay, :count).by(3)
        end

        expect(page).to have_current_path(time_cards_path)
        expect(page).to have_text('Cartão ponto importado para 1 funcionário.')
        expect(page).to have_text('Nenhum funcionário cadastrado com o CPF ou a matrícula de PEDRO SOUZA.')
        expect(html_table_to_rows.drop(1)).to eq(
          [['JOSE SILVA', '01/11/2026 a 30/11/2026', '08:00', '08:00', '03:35', '00:00', '00:00', '']],
        )
        time_card = TimeCard.last
        expect(time_card).to have_attributes(tenant:, employee: jose, start_on: Date.new(2026, 11, 1), end_on: Date.new(2026, 11, 30),
                                             normal_minutes: 480, absence_minutes: 480, overtime_50_minutes: 215)
        expect(time_card.days.map { |day| [day.date, day.status_type] }).to eq(
          [[Date.new(2026, 11, 3), 'worked'], [Date.new(2026, 11, 9), 'absence'], [Date.new(2026, 11, 14), 'day_off']],
        )
      end

      scenario 'rejects a file that is not an Excel spreadsheet' do
        visit time_cards_path
        within('#timeCardImportModal') do
          attach_file 'Arquivos do cartão ponto', Rails.root.join('Gemfile')
          expect { click_on 'Importar' }.not_to change(TimeCard, :count)
        end

        expect(page).to have_text('Arquivos do cartão ponto devem ser planilhas do Excel (.xlsx, .xls)')
      end
    end
  end

  context 'when a user with read access to the time cards is signed in', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }
    let!(:time_card) { create(:time_card, employee: jose) }

    before do
      create(:access, user: operator, resource: hr_resource)
      create(:access, user: operator, resource:, reads: true)
      login_as(operator, scope: :user)
    end

    scenario 'sees the listing and cannot import a time card' do
      visit time_cards_path

      expect(page).to have_css('td', text: 'JOSE SILVA')
      expect(page).to have_no_link('Importar Cartão Ponto')

      file = Rack::Test::UploadedFile.new(secullum_time_card_file(name: 'ANA PAULA', legal_id: '11144477735',
                                                                  days: [['03/11/2026 - Ter', '08:00', '12:00']]),
                                          original_filename: 'ana.xlsx')
      expect do
        page.driver.submit :post, import_time_cards_path, { time_card_import: { files: [file] } }
      end.not_to change(TimeCard, :count)
    end
  end

  context 'when a user without access to the time cards is signed in', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: hr_resource)
      login_as(operator, scope: :user)
    end

    scenario 'does not open the screen' do
      visit time_cards_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_table
    end
  end

  context 'when the screen is opened on a phone', :js, flipper: { hr: :tenant } do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:time_card) { create(:time_card, employee: jose, overtime_50_minutes: 120) }

    before { login_as(owner, scope: :user) }

    scenario 'keeps the essential columns and collapses the actions into a menu' do
      visit time_cards_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'FUNCIONÁRIO')
      expect(page).to have_css('th', text: 'EXTRAS 50%')
      expect(page).to have_no_css('th', text: 'HORAS NORMAIS')

      within("#time_card_#{time_card.id}") { click_link 'Visualizar' }

      expect(page).to have_current_path(time_card_path(time_card))
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
