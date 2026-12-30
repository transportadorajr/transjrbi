require 'rails_helper'

describe 'Employees', :hr do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:hr_resource) { create(:resource, name: 'Módulo de RH', slug: 'hr', writable: false) }
  let!(:resource) { create(:resource, name: 'Funcionários', slug: 'employees') }

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects the listing to the login screen' do
      visit employees_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the HR flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the listing' do
      visit employees_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when the owner opens the logistics subdomain', hr: false, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the employees on the logistics subdomain' do
      visit employees_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when the owner is signed in', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no employees' do
      scenario 'lands on the empty listing from the HR home' do
        visit '/'

        expect(page).to have_current_path(employees_path)
        expect(Employee.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when there are employees' do
      let!(:driver) { create(:driver, tenant:, code: 501) }
      let!(:truck_driver) { create(:job_position, tenant:, name: 'MOTORISTA') }
      let!(:assistant) { create(:job_position, tenant:, name: 'AUXILIAR') }
      let!(:jose) do
        create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', job_position: truck_driver, driver:)
      end
      let!(:ana) do
        create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735', company_type: 'mme', gender_type: 'female',
                          job_position: assistant, work_schedule_type: 'not_scheduled', activated: false)
      end
      let!(:stranger) { create(:employee, tenant: other_tenant, name: 'FUNCIONÁRIO DE OUTRA') }

      scenario 'lists the employees from the HR menu' do
        visit employees_path
        within('.sidebar-desktop') { click_on 'Funcionários' }

        expect(page).to have_current_path(employees_path)
        expect(Employee.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Empresa', 'Cargo', 'Escala', 'Motorista no Atua', 'Situação', 'Ações'],
            ['ANA PAULA', 'MME', 'AUXILIAR', 'Fora da escala', 'Não vinculado', 'Inativo', 'Opções Visualizar Alterar Ativar'],
            ['JOSE SILVA', 'TransJR', 'MOTORISTA', 'Escala 5x2', '501', 'Ativo', 'Opções Visualizar Alterar Inativar'],
          ],
        )
        expect(page).to have_link('Novo Funcionário', href: new_employee_path)
        expect(page).to have_no_text('FUNCIONÁRIO DE OUTRA')
      end

      scenario 'filters the employees' do
        visit employees_path
        fill_in 'Nome', with: 'silva'
        select 'TransJR', from: 'Empresa'
        select 'Escala 5x2', from: 'Escala'
        select 'Ativo', from: 'Situação'
        click_on 'Aplicar Filtros'

        expect(Employee.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Empresa', 'Cargo', 'Escala', 'Motorista no Atua', 'Situação', 'Ações'],
            ['JOSE SILVA', 'TransJR', 'MOTORISTA', 'Escala 5x2', '501', 'Ativo', 'Opções Visualizar Alterar Inativar'],
          ],
        )
      end

      context 'when the employee has every field filled' do
        let!(:mechanic) { create(:workshop_employee, tenant:, name: 'ANA MECÂNICA') }

        before do
          ana.update!(workshop_employee: mechanic, nickname: 'NINA', registration: '0042', cost_center: 'OFICINA',
                      born_on: Date.new(1990, 4, 12), admitted_on: Date.new(2020, 2, 3))
        end

        scenario 'shows an employee' do
          visit employee_path(ana)

          expect(dl_to_hash('#employee_data')).to eq(
            'Nome' => 'ANA PAULA', 'Apelido' => 'NINA', 'CPF' => '111.444.777-35', 'Sexo' => 'Feminino',
            'Data de nascimento' => '12/04/1990', 'Empresa' => 'MME', 'Matrícula' => '0042', 'Data de admissão' => '03/02/2020',
            'Cargo' => 'AUXILIAR', 'Centro de custo' => 'OFICINA', 'Escala' => 'Fora da escala', 'Folga fixa' => 'Sem folga fixa',
            'Motorista no Atua' => 'Não vinculado', 'Funcionário da oficina' => 'ANA MECÂNICA',
            'Programação de embarques' => 'Não aparece nas cargas', 'Situação' => 'Inativo'
          )
        end
      end

      context 'when the employee has no fixed day off and the job position has one' do
        before { assistant.update!(fixed_day_off_type: 'saturday') }

        scenario 'shows the fixed day off of the job position' do
          visit employee_path(ana)

          expect(dl_to_hash('#employee_data')).to eq(
            'Nome' => 'ANA PAULA', 'Apelido' => '-', 'CPF' => '111.444.777-35', 'Sexo' => 'Feminino', 'Data de nascimento' => '-',
            'Empresa' => 'MME', 'Matrícula' => '-', 'Data de admissão' => '-', 'Cargo' => 'AUXILIAR', 'Centro de custo' => '-',
            'Escala' => 'Fora da escala', 'Folga fixa' => 'Sábado (do cargo)', 'Motorista no Atua' => 'Não vinculado',
            'Funcionário da oficina' => 'Não vinculado', 'Programação de embarques' => 'Não aparece nas cargas', 'Situação' => 'Inativo'
          )
          expect(ana.fixed_day_off_type).to be_nil
        end
      end

      context 'when the employee and the job position have fixed days off' do
        before do
          assistant.update!(fixed_day_off_type: 'saturday')
          ana.update!(fixed_day_off_type: 'wednesday')
        end

        scenario 'shows the fixed day off of the employee' do
          visit employee_path(ana)

          expect(dl_to_hash('#employee_data')).to eq(
            'Nome' => 'ANA PAULA', 'Apelido' => '-', 'CPF' => '111.444.777-35', 'Sexo' => 'Feminino', 'Data de nascimento' => '-',
            'Empresa' => 'MME', 'Matrícula' => '-', 'Data de admissão' => '-', 'Cargo' => 'AUXILIAR', 'Centro de custo' => '-',
            'Escala' => 'Fora da escala', 'Folga fixa' => 'Quarta-feira', 'Motorista no Atua' => 'Não vinculado',
            'Funcionário da oficina' => 'Não vinculado', 'Programação de embarques' => 'Não aparece nas cargas', 'Situação' => 'Inativo'
          )
          expect(ana.reload.fixed_day_off_type).to eq('wednesday')
        end

        scenario 'goes back to the fixed day off of the job position' do
          visit edit_employee_path(ana)

          expect(page).to have_select('Folga fixa', selected: 'Quarta-feira')

          select 'Usar a do cargo', from: 'Folga fixa'

          expect { click_on 'Salvar Alterações' }.not_to change(Employee, :count)

          expect(page).to have_text('Funcionário atualizado com sucesso.')
          expect(ana.reload.fixed_day_off_type).to be_nil
          expect(dl_to_hash('#employee_data')).to eq(
            'Nome' => 'ANA PAULA', 'Apelido' => '-', 'CPF' => '111.444.777-35', 'Sexo' => 'Feminino', 'Data de nascimento' => '-',
            'Empresa' => 'MME', 'Matrícula' => '-', 'Data de admissão' => '-', 'Cargo' => 'AUXILIAR', 'Centro de custo' => '-',
            'Escala' => 'Fora da escala', 'Folga fixa' => 'Sábado (do cargo)', 'Motorista no Atua' => 'Não vinculado',
            'Funcionário da oficina' => 'Não vinculado', 'Programação de embarques' => 'Não aparece nas cargas', 'Situação' => 'Inativo'
          )
        end
      end

      context 'when the employee has taken vacations' do
        let!(:vacation_resource) { create(:resource, name: 'Férias', slug: 'vacations') }

        around { |example| travel_to(Time.zone.local(2026, 11, 24, 10)) { example.run } }

        before do
          jose.update!(admitted_on: Date.new(2024, 3, 10))
          create(:vacation, employee: jose, start_on: Date.new(2025, 4, 1), end_on: Date.new(2025, 4, 20), sold_days: 10)
        end

        scenario 'shows the vacations of each acquisition period of the employee' do
          visit employee_path(jose)

          expect(Vacation.count).to eq(1)
          within('#vacation_periods') do
            expect(html_table_to_rows).to eq(
              [
                ['Período aquisitivo', 'Gozar até', 'Gozados + vendidos', 'Saldo (dias)', 'Situação'],
                ['10/03/2026 a 09/03/2027', '09/03/2028', '0 + 0', '30', 'Em aquisição'],
                ['10/03/2025 a 09/03/2026', '09/03/2027', '0 + 0', '30', 'Em dia'],
                ['10/03/2024 a 09/03/2025', '09/03/2026', '20 + 10', '0', 'Gozadas'],
              ],
            )
            expect(page).to have_link('Lançar férias', href: new_vacation_path(employee_id: jose.id))
          end
        end
      end

      context 'when the employee was admitted more than two years ago' do
        let!(:vacation_resource) { create(:resource, name: 'Férias', slug: 'vacations') }

        around { |example| travel_to(Time.zone.local(2026, 11, 24, 10)) { example.run } }

        before { jose.update!(admitted_on: Date.new(2022, 11, 1)) }

        scenario 'shows only the acquisition periods that ended in the last two years' do
          visit employee_path(jose)

          expect(Vacation.count).to eq(0)
          within('#vacation_periods') do
            expect(html_table_to_rows).to eq(
              [
                ['Período aquisitivo', 'Gozar até', 'Gozados + vendidos', 'Saldo (dias)', 'Situação'],
                ['01/11/2026 a 31/10/2027', '31/10/2028', '0 + 0', '30', 'Em aquisição'],
                ['01/11/2025 a 31/10/2026', '31/10/2027', '0 + 0', '30', 'Em dia'],
                ['01/11/2024 a 31/10/2025', '31/10/2026', '0 + 0', '30', 'Vencidas'],
              ],
            )
          end
        end
      end

      context 'when the employee has no CPF' do
        before { jose.update!(legal_id: nil) }

        scenario 'shows the CPF as not informed and requires it on the edit' do
          visit employee_path(jose)

          expect(dl_to_hash('#employee_data')).to include('CPF' => 'Não informado')

          click_on 'Alterar'
          click_on 'Salvar Alterações'

          expect(page).to have_text('CPF não pode ficar em branco')
          expect(jose.reload.legal_id).to be_nil
        end
      end

      scenario 'edits an employee' do
        visit employee_path(jose)
        click_on 'Alterar'

        fill_in 'Apelido', with: 'Zé'
        select 'Fora da escala', from: 'Escala'
        select 'AUXILIAR', from: 'Cargo'

        select 'Sexta-feira', from: 'Folga fixa'

        expect { click_on 'Salvar Alterações' }.not_to change(Employee, :count)

        expect(page).to have_current_path(employee_path(jose))
        expect(page).to have_text('Funcionário atualizado com sucesso.')
        expect(jose.reload).to have_attributes(nickname: 'ZÉ', work_schedule_type: 'not_scheduled', driver_code: nil,
                                               job_position: assistant, fixed_day_off_type: 'friday')
      end

      context 'when a job position is inactive' do
        let!(:former) { create(:job_position, tenant:, name: 'ENCARREGADO', activated: false) }
        let!(:carlos) { create(:employee, tenant:, name: 'CARLOS LIMA', legal_id: '39053344705', job_position: former) }

        scenario 'offers only the active job positions and the current one of the employee' do
          create(:job_position, tenant: other_tenant, name: 'CARGO DE OUTRA')

          visit edit_employee_path(jose)

          expect(page).to have_select('Cargo', options: ['Sem cargo', 'AUXILIAR', 'MOTORISTA'], selected: 'MOTORISTA')

          visit edit_employee_path(carlos)

          expect(page).to have_select('Cargo', options: ['Sem cargo', 'AUXILIAR', 'ENCARREGADO', 'MOTORISTA'],
                                               selected: 'ENCARREGADO')
        end
      end

      scenario 'removes the job position of an employee' do
        visit edit_employee_path(jose)
        select 'Sem cargo', from: 'Cargo'
        click_on 'Salvar Alterações'

        expect(page).to have_text('Funcionário atualizado com sucesso.')
        expect(jose.reload.job_position).to be_nil
      end

      context 'when the employee is in the experience period' do
        around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

        before { jose.update!(admitted_on: Date.new(2026, 10, 1)) }

        scenario 'shows the end of each experience period' do
          visit employee_path(jose)

          expect(dl_to_hash('#admission_data')).to eq(
            'Data de admissão' => '01/10/2026', '1º período de experiência' => '45 dias, até 14/11/2026',
            '2º período de experiência' => '45 dias, até 29/12/2026', 'Situação da experiência' => 'Em experiência'
          )
          expect(page).to have_no_css('#dismissal')
          expect(page).to have_link('Registrar demissão', href: edit_employee_dismissal_path(jose))
        end

        scenario 'changes the split of the experience period' do
          visit edit_employee_path(jose)

          expect(page).to have_field('1º período de experiência (dias)', with: '45')
          expect(page).to have_text('O 2º período é calculado: 45 dias, completando 90 dias de experiência.')

          fill_in '1º período de experiência (dias)', with: '30'

          expect { click_on 'Salvar Alterações' }.not_to change(Employee, :count)

          expect(page).to have_text('Funcionário atualizado com sucesso.')
          expect(jose.reload).to have_attributes(first_experience_days: 30, second_experience_days: 60)
          expect(dl_to_hash('#admission_data')).to include(
            '1º período de experiência' => '30 dias, até 30/10/2026', '2º período de experiência' => '60 dias, até 29/12/2026',
          )
        end

        scenario 'shows the error of a first experience period longer than 90 days' do
          visit edit_employee_path(jose)
          fill_in '1º período de experiência (dias)', with: '91'
          click_on 'Salvar Alterações'

          expect(page).to have_text('1º período de experiência (dias) deve ser menor ou igual a 90')
          expect(jose.reload.first_experience_days).to eq(45)
        end
      end

      context 'when registering a dismissal' do
        around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

        before { jose.update!(admitted_on: Date.new(2024, 3, 10)) }

        scenario 'registers the dismissal through the modal and deactivates the employee', :js do
          visit employee_path(jose)
          click_on 'Registrar demissão'

          within_modal('#employee_dismissal_modal') do
            expect(page).to have_field('Data de saída', with: '2026-11-25')
            fill_in 'Data de saída', with: Date.new(2026, 11, 20)

            expect { click_on 'Salvar demissão' }.not_to change(Employee, :count)
          end

          expect(page).to have_text('Demissão registrada com sucesso.')
          expect(jose.reload).to have_attributes(dismissed_on: Date.new(2026, 11, 20), severance_paid_on: nil)
          expect(jose).not_to be_activated
          expect(dl_to_hash('#dismissal_data')).to eq(
            'DATA DE SAÍDA' => '20/11/2026', 'PRAZO PARA PAGAR A RESCISÃO' => '30/11/2026',
            'DATA DO PAGAMENTO DA RESCISÃO' => '-', 'SITUAÇÃO DA RESCISÃO' => 'A pagar'
          )
          expect(dl_to_hash('#employee_data')).to include('SITUAÇÃO' => 'Inativo')
        end

        scenario 'shows the error of a dismissal before the admission', :js do
          visit employee_path(jose)
          click_on 'Registrar demissão'

          within_modal('#employee_dismissal_modal') do
            fill_in 'Data de saída', with: Date.new(2024, 3, 1)
            click_on 'Salvar demissão'

            expect(page).to have_text('não pode ser anterior à data de admissão')
          end

          expect(jose.reload).to have_attributes(dismissed_on: nil)
          expect(jose).to be_activated
        end

        context 'when the employee is already dismissed' do
          before { jose.update!(dismissed_on: Date.new(2026, 11, 10), activated: false) }

          scenario 'shows the overdue severance and registers its payment on a phone', :js do
            use_mobile_screen
            visit employee_path(jose)

            expect(dl_to_hash('#dismissal_data')).to include('SITUAÇÃO DA RESCISÃO' => 'Atrasada')

            click_on 'Alterar demissão'

            within_modal('#employee_dismissal_modal') do
              expect(page).to have_field('Data de saída', with: '2026-11-10')
              expect(page).to have_text('Prazo para pagar até 20/11/2026.')
              fill_in 'Data do pagamento da rescisão', with: Date.new(2026, 11, 24)

              expect { click_on 'Salvar demissão' }.not_to change(Employee, :count)
            end

            expect(page).to have_text('Demissão registrada com sucesso.')
            expect(jose.reload).to have_attributes(dismissed_on: Date.new(2026, 11, 10), severance_paid_on: Date.new(2026, 11, 24))
            expect(dl_to_hash('#dismissal_data')).to eq(
              'DATA DE SAÍDA' => '10/11/2026', 'PRAZO PARA PAGAR A RESCISÃO' => '20/11/2026',
              'DATA DO PAGAMENTO DA RESCISÃO' => '24/11/2026', 'SITUAÇÃO DA RESCISÃO' => 'Paga'
            )
          end
        end

        scenario 'does not register the dismissal of an employee of another tenant' do
          visit employee_path(jose)

          page.driver.submit :patch, employee_dismissal_path(stranger), { employee_dismissal: { dismissed_on: '2026-11-20' } }

          expect(page.status_code).to eq(404)
          expect(stranger.reload.dismissed_on).to be_nil
        end
      end

      scenario 'lists an employee as responsible for the shipments' do
        visit edit_employee_path(jose)

        expect(page).to have_unchecked_field('Responsável por cargas na programação de embarques')
        check 'Responsável por cargas na programação de embarques'

        expect { click_on 'Salvar Alterações' }.not_to change(Employee, :count)

        expect(page).to have_text('Funcionário atualizado com sucesso.')
        expect(jose.reload).to be_in_cargo_shipments
        expect(dl_to_hash('#employee_data')).to eq(
          'Nome' => 'JOSE SILVA', 'Apelido' => '-', 'CPF' => '529.982.247-25', 'Sexo' => 'Masculino', 'Data de nascimento' => '-',
          'Empresa' => 'TransJR', 'Matrícula' => '-', 'Data de admissão' => '-', 'Cargo' => 'MOTORISTA', 'Centro de custo' => '-',
          'Escala' => 'Escala 5x2', 'Folga fixa' => 'Sem folga fixa', 'Motorista no Atua' => 'Não vinculado',
          'Funcionário da oficina' => 'Não vinculado', 'Programação de embarques' => 'Responsável por cargas', 'Situação' => 'Ativo'
        )
      end

      scenario 'deactivates an employee from the listing' do
        visit employees_path

        expect { page.driver.submit :patch, deactivate_employee_path(jose), {} }.not_to change(Employee, :count)

        expect(page).to have_text('Registro inativado com sucesso.')
        expect(jose.reload).not_to be_activated
      end

      scenario 'does not open an employee of another tenant' do
        visit employee_path(stranger)

        expect(page.status_code).to eq(404)
      end
    end

    context 'when creating an employee' do
      let!(:mechanic) { create(:workshop_employee, tenant:, name: 'CARLOS MECÂNICO') }
      let!(:truck_driver) { create(:job_position, tenant:, name: 'MOTORISTA') }
      let!(:transport_document) do
        create(:atua_transport_document, tenant:, driver_code: 777, driver_document_digits: '52998224725')
      end

      scenario 'creates an employee linked to the Atua driver of the CPF' do
        visit employees_path
        click_on 'Novo Funcionário'

        fill_in 'Nome', with: 'Carlos Pereira'
        fill_in 'CPF', with: '529.982.247-25'
        select 'Masculino', from: 'Sexo'
        select 'MM Espinola', from: 'Empresa'
        fill_in 'Data de admissão', with: '2021-06-01'
        select 'CARLOS MECÂNICO', from: 'Funcionário da oficina'
        select 'MOTORISTA', from: 'Cargo'

        expect { click_on 'Cadastrar Funcionário' }.to change(Employee, :count).by(1).and change(Driver, :count).by(1)

        employee = Employee.last
        expect(page).to have_current_path(employee_path(employee))
        expect(page).to have_text('Funcionário cadastrado com sucesso.')
        expect(employee).to have_attributes(
          tenant:, name: 'CARLOS PEREIRA', legal_id: '52998224725', gender_type: 'male', company_type: 'mm_espinola',
          admitted_on: Date.new(2021, 6, 1), first_experience_days: 45, work_schedule_type: 'five_two', workshop_employee: mechanic,
          driver_code: 777, job_position: truck_driver, fixed_day_off_type: nil
        )
        expect(employee).to be_activated
      end

      scenario 'shows the error of an invalid CPF' do
        visit new_employee_path

        fill_in 'Nome', with: 'Carlos Pereira'
        fill_in 'CPF', with: '529.982.247-00'
        select 'Masculino', from: 'Sexo'
        select 'TransJR', from: 'Empresa'

        expect { click_on 'Cadastrar Funcionário' }.not_to change(Employee, :count)

        expect(page).to have_text('CPF não é válido')
      end
    end
  end

  context 'when the owner is signed in on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:truck_driver) { create(:job_position, tenant:, name: 'MOTORISTA') }
    let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', job_position: truck_driver) }

    before do
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'keeps only the essential columns' do
      visit employees_path

      expect(page).to have_css('td', text: 'JOSE SILVA')
      expect(page).to have_no_css('td', text: 'MOTORISTA')
      expect(page).to have_no_css('td', text: 'TransJR')
    end
  end

  context 'when a user with read access to the employees is signed in', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: hr_resource, creates: false)
      create(:access, user: operator, resource:, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'sees the listing without the create button and cannot create an employee' do
      visit employees_path

      expect(page).to have_css('h1.page-title', text: 'Funcionários')
      expect(page).to have_no_link('Novo Funcionário')

      expect do
        page.driver.submit :post, employees_path, { employee: { name: 'CARLOS', legal_id: '52998224725' } }
      end.not_to change(Employee, :count)
    end
  end
end
