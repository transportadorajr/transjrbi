require 'rails_helper'

describe 'Job positions', :hr do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:hr_resource) { create(:resource, name: 'Módulo de RH', slug: 'hr', writable: false) }
  let!(:resource) { create(:resource, name: 'Cargos', slug: 'job_positions') }

  context 'without a signed in user', flipper: :hr do
    scenario 'redirects the listing to the login screen' do
      visit job_positions_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the HR flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the listing' do
      visit job_positions_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when the owner is signed in', flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no job positions' do
      scenario 'shows the empty listing' do
        visit job_positions_path

        expect(JobPosition.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when there are job positions' do
      let!(:truck_driver) { create(:job_position, tenant:, name: 'MOTORISTA', area_type: 'driver') }
      let!(:assistant) { create(:job_position, tenant:, name: 'AUXILIAR', fixed_day_off_type: 'saturday', activated: false) }
      let!(:stranger) { create(:job_position, tenant: other_tenant, name: 'CARGO DE OUTRA') }

      before do
        create(:employee, tenant:, legal_id: '52998224725', job_position: truck_driver)
        create(:employee, tenant:, legal_id: '11144477735', job_position: truck_driver)
      end

      scenario 'lists the job positions from the HR menu' do
        visit employees_path
        within('.sidebar-desktop') { click_on 'Cargos' }

        expect(page).to have_current_path(job_positions_path)
        expect(JobPosition.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Função', 'Folga fixa', 'Funcionários', 'Situação', 'Ações'],
            ['AUXILIAR', 'Administrativo', 'Sábado', '0', 'Inativo', 'Opções Alterar Ativar'],
            ['MOTORISTA', 'Motoristas', 'Sem folga fixa', '2', 'Ativo', 'Opções Alterar Inativar'],
          ],
        )
        expect(page).to have_link('Novo Cargo', href: new_job_position_path)
        expect(page).to have_no_text('CARGO DE OUTRA')
      end

      scenario 'filters the job positions' do
        visit job_positions_path
        fill_in 'Nome', with: 'motor'
        select 'Ativo', from: 'Situação'
        click_on 'Aplicar Filtros'

        expect(JobPosition.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Função', 'Folga fixa', 'Funcionários', 'Situação', 'Ações'],
            ['MOTORISTA', 'Motoristas', 'Sem folga fixa', '2', 'Ativo', 'Opções Alterar Inativar'],
          ],
        )
      end

      scenario 'filters the job positions by area' do
        visit job_positions_path
        select 'Administrativo', from: 'Função'
        click_on 'Aplicar Filtros'

        expect(JobPosition.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'Função', 'Folga fixa', 'Funcionários', 'Situação', 'Ações'],
            ['AUXILIAR', 'Administrativo', 'Sábado', '0', 'Inativo', 'Opções Alterar Ativar'],
          ],
        )
      end

      scenario 'edits a job position' do
        visit job_positions_path
        within("#job_position_#{truck_driver.id} .inline-actions") { click_on 'Alterar' }

        expect(page).to have_select('Função', selected: 'Motoristas')
        fill_in 'Nome', with: 'motorista carreteiro'
        select 'Mecânicos', from: 'Função'
        select 'Quarta-feira', from: 'Folga fixa'

        expect { click_on 'Salvar Alterações' }.not_to change(JobPosition, :count)

        expect(page).to have_current_path(job_positions_path)
        expect(page).to have_text('Cargo atualizado com sucesso.')
        expect(truck_driver.reload).to have_attributes(name: 'MOTORISTA CARRETEIRO', area_type: 'mechanic', fixed_day_off_type: 'wednesday')
        expect(truck_driver).to be_activated
      end

      scenario 'removes the fixed day off of a job position' do
        visit edit_job_position_path(assistant)

        expect(page).to have_select('Folga fixa', selected: 'Sábado')

        select 'Sem folga fixa', from: 'Folga fixa'

        expect { click_on 'Salvar Alterações' }.not_to change(JobPosition, :count)

        expect(page).to have_text('Cargo atualizado com sucesso.')
        expect(assistant.reload.fixed_day_off_type).to be_nil
      end

      scenario 'shows the error of a name already registered' do
        visit new_job_position_path
        fill_in 'Nome', with: 'Motorista'

        expect { click_on 'Cadastrar Cargo' }.not_to change(JobPosition, :count)

        expect(page).to have_text('Nome já está em uso')
      end

      scenario 'deactivates a job position from the listing' do
        visit job_positions_path

        expect { page.driver.submit :patch, deactivate_job_position_path(truck_driver), {} }
          .not_to change(JobPosition, :count)

        expect(page).to have_text('Registro inativado com sucesso.')
        expect(truck_driver.reload).not_to be_activated
      end

      scenario 'does not edit a job position of another tenant' do
        visit edit_job_position_path(stranger)

        expect(page.status_code).to eq(404)
      end
    end

    context 'when a job position with employees gets a fixed day off', :inline_jobs do
      let!(:base_city) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }
      let!(:truck_driver) { create(:job_position, tenant:, name: 'MOTORISTA', area_type: 'driver') }
      let!(:employee) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725', job_position: truck_driver) }

      around { |example| travel_to(Time.zone.local(2026, 12, 8, 10)) { example.run } }

      scenario 'moves the fixed day off on the schedule of the current and the coming week' do
        visit edit_job_position_path(truck_driver)
        select 'Segunda-feira', from: 'Folga fixa'

        expect { click_on 'Salvar Alterações' }.to change(WorkScheduleDay, :count).by(1)

        expect(page).to have_text('Cargo atualizado com sucesso.')

        visit edit_job_position_path(truck_driver)
        select 'Quarta-feira', from: 'Folga fixa'

        expect { click_on 'Salvar Alterações' }.to change(WorkScheduleDay, :count).by(1).and not_change(JobPosition, :count)

        expect(page).to have_text('Cargo atualizado com sucesso.')
        expect(truck_driver.reload.fixed_day_off_type).to eq('wednesday')
        expect(WorkScheduleDay.order(:date).map { |day| [day.employee, day.date, day.kind_type, day.city] }).to eq(
          [
            [employee, Date.new(2026, 12, 9), 'day_off', base_city],
            [employee, Date.new(2026, 12, 16), 'day_off', base_city],
          ],
        )
      end

      scenario 'removes the upcoming fixed days off when the fixed day off is removed' do
        visit edit_job_position_path(truck_driver)
        select 'Segunda-feira', from: 'Folga fixa'
        click_on 'Salvar Alterações'

        visit edit_job_position_path(truck_driver)
        select 'Sem folga fixa', from: 'Folga fixa'

        expect { click_on 'Salvar Alterações' }.to change(WorkScheduleDay, :count).by(-1).and not_change(JobPosition, :count)

        expect(page).to have_text('Cargo atualizado com sucesso.')
        expect(truck_driver.reload.fixed_day_off_type).to be_nil
      end
    end

    scenario 'creates a job position' do
      visit job_positions_path
      click_on 'Novo Cargo'

      fill_in 'Nome', with: ' mecânico  '

      expect(page).to have_select('Função', selected: 'Administrativo')

      select 'Mecânicos', from: 'Função'

      select 'Sábado', from: 'Folga fixa'

      expect { click_on 'Cadastrar Cargo' }.to change(JobPosition, :count).by(1)

      job_position = JobPosition.last
      expect(page).to have_current_path(job_positions_path)
      expect(page).to have_text('Cargo cadastrado com sucesso.')
      expect(job_position).to have_attributes(tenant:, name: 'MECÂNICO', area_type: 'mechanic', fixed_day_off_type: 'saturday')
      expect(job_position).to be_activated
    end

    scenario 'creates the job position of the third party drivers' do
      visit new_job_position_path
      fill_in 'Nome', with: 'motorista terceiro'
      select 'Motoristas terceiros', from: 'Função'

      expect { click_on 'Cadastrar Cargo' }.to change(JobPosition, :count).by(1)
      expect(page).to have_text('Cargo cadastrado com sucesso.')
      expect(JobPosition.last).to have_attributes(tenant:, name: 'MOTORISTA TERCEIRO', area_type: 'third_party_driver')
    end
  end

  context 'when the owner is signed in on a phone', :js, flipper: :hr do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      create(:job_position, tenant:, name: 'MOTORISTA')
      use_mobile_screen
      login_as(owner, scope: :user)
    end

    scenario 'keeps only the essential columns' do
      visit job_positions_path

      expect(page).to have_css('td', text: 'MOTORISTA')
      expect(page).to have_no_css('th', text: 'Funcionários')
      expect(page).to have_no_css('th', text: 'Função')
      expect(page).to have_no_css('th', text: 'Folga fixa')
    end
  end

  context 'when a user with read access to the job positions is signed in', flipper: :hr do
    let!(:operator) { create(:user, tenant:) }

    before do
      create(:access, user: operator, resource: hr_resource, creates: false)
      create(:access, user: operator, resource:, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'sees the listing without the create button and cannot create a job position' do
      visit job_positions_path

      expect(page).to have_css('h1.page-title', text: 'Cargos')
      expect(page).to have_no_link('Novo Cargo')

      expect do
        page.driver.submit :post, job_positions_path, { job_position: { name: 'MOTORISTA' } }
      end.not_to change(JobPosition, :count)
    end
  end
end
