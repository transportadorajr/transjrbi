require 'rails_helper'

describe 'Disciplinary actions', :hr do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:hr_resource) { create(:resource, name: 'Módulo de RH', slug: 'hr', writable: false) }
  let!(:resource) { create(:resource, name: 'Advertências e suspensões', slug: 'disciplinary_actions') }
  let!(:employees_resource) { create(:resource, name: 'Funcionários', slug: 'employees') }
  let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725') }
  let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', company_type: 'mme') }

  around { |example| travel_to(Time.zone.local(2026, 12, 1, 10)) { example.run } }

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects the listing to the login screen' do
      visit disciplinary_actions_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when a user reads the employees without access to the disciplinary actions', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:disciplinary_action, employee: jose, reason: 'Atraso na saída')
      create(:access, user: operator, resource: hr_resource, creates: false)
      create(:access, user: operator, resource: employees_resource, creates: true)
      login_as(operator, scope: :user)
    end

    scenario 'does not see the disciplinary actions' do
      visit employee_path(jose)

      expect(page).to have_css('h1.page-title', text: 'JOSE SILVA')
      expect(page).to have_no_css('#disciplinary_actions')
      expect(page).to have_no_link('Advertências')

      visit disciplinary_actions_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_text('Atraso na saída')

      expect do
        page.driver.submit :post, disciplinary_actions_path,
                           { disciplinary_action: { employee_id: jose.id, kind_type: 'verbal_warning', occurred_on: '2026-12-01', reason: 'Outro' } }
      end.not_to change(DisciplinaryAction, :count)
    end
  end

  context 'when a user reads the disciplinary actions without changing them', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:disciplinary_action, employee: jose, reason: 'Atraso na saída')
      create(:access, user: operator, resource: hr_resource, creates: false)
      create(:access, user: operator, resource:, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'lists the disciplinary actions without the actions' do
      visit disciplinary_actions_path

      expect(DisciplinaryAction.count).to eq(1)
      expect(html_table_to_rows).to eq(
        [
          ['Funcionário', 'Tipo', 'Data da ocorrência', 'Suspensão', 'Motivo', 'Ações'],
          ['JOSE SILVA', 'Advertência verbal', '10/11/2026', '-', 'Atraso na saída', ''],
        ],
      )
      expect(page).to have_no_link('Registrar Advertência')
    end
  end

  context 'when the owner is signed in', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are disciplinary actions' do
      let!(:jose_verbal) do
        create(:disciplinary_action, employee: jose, kind_type: 'verbal_warning', occurred_on: Date.new(2026, 10, 5), reason: 'Atraso na saída')
      end
      let!(:jose_suspension) do
        create(:disciplinary_action, :suspension, employee: jose, occurred_on: Date.new(2026, 11, 20), reason: 'Reincidência no atraso',
                                                  suspension_days: 3, suspension_start_on: Date.new(2026, 11, 23), notes: 'CIENTE')
      end
      let!(:ana_written) do
        create(:disciplinary_action, employee: ana, kind_type: 'written_warning', occurred_on: Date.new(2026, 11, 10), reason: 'Uso do celular')
      end

      before { create(:disciplinary_action, employee: create(:employee, tenant: other_tenant, name: 'FUNCIONÁRIO DE OUTRA')) }

      scenario 'lists the disciplinary actions from the HR menu, the most recent first' do
        visit disciplinary_actions_path
        within('.sidebar-desktop') { click_on 'Advertências' }

        expect(page).to have_current_path(disciplinary_actions_path)
        expect(DisciplinaryAction.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Funcionário', 'Tipo', 'Data da ocorrência', 'Suspensão', 'Motivo', 'Ações'],
            ['JOSE SILVA', 'Suspensão', '20/11/2026', '3 dias: 23/11/2026 a 25/11/2026', 'Reincidência no atraso', 'Opções Alterar Excluir'],
            ['ANA PAULA', 'Advertência escrita', '10/11/2026', '-', 'Uso do celular', 'Opções Alterar Excluir'],
            ['JOSE SILVA', 'Advertência verbal', '05/10/2026', '-', 'Atraso na saída', 'Opções Alterar Excluir'],
          ],
        )
        expect(page).to have_css('.counter-card', text: "Total de registros\n3")
        expect(page).to have_css('.counter-card', text: "Suspensão\n1")
        expect(page).to have_link('Registrar Advertência', href: new_disciplinary_action_path)
        expect(page).to have_no_text('FUNCIONÁRIO DE OUTRA')
      end

      scenario 'filters the disciplinary actions by employee, kind and period' do
        visit disciplinary_actions_path(name: 'jose', kind_type: 'suspension')

        expect(DisciplinaryAction.count).to eq(4)
        expect(html_table_to_rows.drop(1).map { |row| row.first(3) }).to eq([['JOSE SILVA', 'Suspensão', '20/11/2026']])

        visit disciplinary_actions_path(start_date: '2026-11-01', end_date: '2026-11-15', company_type: 'mme')

        expect(html_table_to_rows.drop(1).map { |row| row.first(3) }).to eq([['ANA PAULA', 'Advertência escrita', '10/11/2026']])
        expect(page).to have_css('.counter-card', text: "Total de registros\n1")
      end

      scenario 'sorts the disciplinary actions by employee' do
        visit disciplinary_actions_path(sort: 'employee_name', direction: 'asc')

        expect(DisciplinaryAction.count).to eq(4)
        expect(html_table_to_rows.drop(1).map { |row| row.first(3) }).to eq(
          [
            ['ANA PAULA', 'Advertência escrita', '10/11/2026'],
            ['JOSE SILVA', 'Suspensão', '20/11/2026'],
            ['JOSE SILVA', 'Advertência verbal', '05/10/2026'],
          ],
        )
      end

      scenario 'edits a disciplinary action' do
        visit disciplinary_actions_path
        within("#disciplinary_action_#{jose_verbal.id}") { click_on 'Alterar', match: :first }

        expect(page).to have_select('disciplinary_action[employee_id]', selected: 'JOSE SILVA', disabled: true)
        select 'Advertência escrita', from: 'Tipo'
        fill_in 'Motivo', with: 'Atraso na saída da viagem'

        expect { click_on 'Salvar Alterações' }.not_to change(DisciplinaryAction, :count)

        expect(page).to have_text('Advertência atualizada com sucesso.')
        expect(jose_verbal.reload).to have_attributes(employee: jose, kind_type: 'written_warning', occurred_on: Date.new(2026, 10, 5),
                                                      reason: 'Atraso na saída da viagem', suspension_days: nil, suspension_start_on: nil)
      end

      scenario 'deletes a disciplinary action' do
        visit disciplinary_actions_path

        expect { page.driver.submit :delete, disciplinary_action_path(ana_written), {} }.to change(DisciplinaryAction, :count).by(-1)

        expect(page).to have_text('Advertência excluída com sucesso.')
        expect(DisciplinaryAction.exists?(ana_written.id)).to be(false)
      end

      scenario 'does not show a disciplinary action of another tenant' do
        other = DisciplinaryAction.find_by!(tenant: other_tenant)

        visit edit_disciplinary_action_path(other)

        expect(page.status_code).to eq(404)
      end

      scenario 'shows the disciplinary actions on the employee page' do
        visit employee_path(jose)

        within('#disciplinary_actions') do
          expect(html_table_to_rows).to eq(
            [
              ['Tipo', 'Data da ocorrência', 'Suspensão', 'Motivo', 'Ações'],
              ['Suspensão', '20/11/2026', '3 dias: 23/11/2026 a 25/11/2026', 'Reincidência no atraso', 'Opções Alterar Excluir'],
              ['Advertência verbal', '05/10/2026', '-', 'Atraso na saída', 'Opções Alterar Excluir'],
            ],
          )
          expect(page).to have_link('Registrar advertência', href: new_disciplinary_action_path(employee_id: jose.id))
        end
      end

      scenario 'exports the disciplinary actions to PDF' do
        visit disciplinary_actions_path(format: :pdf)

        text = PDF::Inspector::Text.analyze(page.body).strings.join
        expect(page.response_headers['Content-Type']).to include('application/pdf')
        expect(DisciplinaryAction.count).to eq(4)
        expect(text).to include('Relatório de Advertências e Suspensões', 'ANA PAULA', 'JOSE SILVA', 'Advertência escrita', 'Reincidência no atraso')
        expect(text).not_to include('FUNCIONÁRIO DE OUTRA')
      end

      scenario 'exports the disciplinary actions to Excel', :xlsx_service, flipper: { hr: :tenant } do
        visit disciplinary_actions_path(kind_type: 'suspension')
        click_on 'Exportar Excel'

        expect(page.response_headers['Content-Disposition']).to include('attachment', "advertencias-e-suspensoes-#{Date.current.iso8601}.xlsx")
        expect(downloaded_xlsx_rows.first).to eq(
          ['Funcionário', 'Tipo', 'Data da ocorrência', 'Motivo', 'Observações', 'Dias de suspensão', 'Início da suspensão', 'Criado em',
           'Atualizado em', 'Fim da suspensão'],
        )
        expect(downloaded_xlsx_rows.drop(1).map { |row| row.first(7) + [row.last] }).to eq(
          [['JOSE SILVA', 'Suspensão', Date.new(2026, 11, 20), 'Reincidência no atraso', 'CIENTE', 3, Date.new(2026, 11, 23), Date.new(2026, 11, 25)]],
        )
      end
    end

    context 'when there are no disciplinary actions' do
      scenario 'shows the empty listing' do
        visit disciplinary_actions_path

        expect(DisciplinaryAction.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    scenario 'registers a suspension from the employee page' do
      visit employee_path(ana)
      within('#disciplinary_actions') { click_on 'Registrar advertência' }

      select 'Suspensão', from: 'Tipo'
      fill_in 'Data da ocorrência', with: '2026-11-30'
      fill_in 'Motivo', with: 'Abandono do posto'
      fill_in 'Início da suspensão', with: '2026-12-01'
      fill_in 'Dias de suspensão', with: '2'

      expect { click_on 'Registrar Advertência' }.to change(DisciplinaryAction, :count).by(1)

      expect(page).to have_current_path(disciplinary_actions_path)
      expect(page).to have_text('Advertência registrada com sucesso.')
      expect(DisciplinaryAction.last).to have_attributes(tenant:, employee: ana, kind_type: 'suspension', occurred_on: Date.new(2026, 11, 30),
                                                         reason: 'Abandono do posto', suspension_days: 2, suspension_start_on: Date.new(2026, 12, 1))
    end

    scenario 'shows the validation errors of a suspension' do
      visit new_disciplinary_action_path(employee_id: ana.id)

      select 'Suspensão', from: 'Tipo'
      fill_in 'Motivo', with: 'Abandono do posto'
      fill_in 'Início da suspensão', with: '2026-12-01'
      fill_in 'Dias de suspensão', with: '31'

      expect { click_on 'Registrar Advertência' }.not_to change(DisciplinaryAction, :count)

      expect(page).to have_text('Dias de suspensão deve ser menor ou igual a 30')
    end
  end

  context 'when the owner is signed in on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'picks the employee and shows the suspension fields only for a suspension' do
      visit new_disciplinary_action_path

      expect(page).to have_field('Motivo')
      expect(page).to have_no_field('Dias de suspensão')

      within('#disciplinary_action_employee_select') do
        find('.select2-trigger').click
        find('.select2-search').fill_in(with: 'jose')
        find('.select2-option', text: 'JOSE SILVA').click
      end
      select 'Suspensão', from: 'Tipo'
      fill_in 'Motivo', with: 'Abandono do posto'
      fill_in 'Início da suspensão', with: '2026-12-02'
      fill_in 'Dias de suspensão', with: '1'

      expect { click_on 'Registrar Advertência' }.to change(DisciplinaryAction, :count).by(1)

      expect(page).to have_text('Advertência registrada com sucesso.')
      expect(page).to have_css('td', text: 'JOSE SILVA')
      expect(page).to have_no_css('td', text: 'Abandono do posto')
      expect(DisciplinaryAction.last).to have_attributes(employee: jose, kind_type: 'suspension', suspension_days: 1,
                                                         suspension_start_on: Date.new(2026, 12, 2), occurred_on: Date.new(2026, 12, 1))
    end
  end
end
