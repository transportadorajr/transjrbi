require 'rails_helper'

describe 'Vehicle component changes', :maintenance do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Trocas na estrada', slug: 'vehicle_component_changes') }
  let!(:maintenance_resource) { create(:resource, name: 'Módulo de manutenção', slug: 'maintenance', writable: false) }
  let!(:scania) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'SCANIA') }
  let!(:mercedes) { create(:atua_vehicle, tenant:, plate: 'TBR2J02', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'MERCEDES-BENZ') }

  before { travel_to(Time.zone.local(2026, 12, 2, 10)) }

  context 'when the maintenance flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the screen' do
      visit vehicle_component_changes_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when the owner is signed in', flipper: :maintenance do
    let!(:owner) { create(:user, tenant:, user_type: :owner, name: 'Bruna Dona') }

    before { login_as(owner, scope: :user) }

    context 'when there are changes' do
      let!(:oil) do
        create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :oil, changed_on: Date.new(2026, 11, 23), odometer_km: 462_512,
                                          interval_km: 40_000)
      end
      let!(:arla) do
        create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :arla_filter, changed_on: Date.new(2026, 11, 19),
                                          odometer_km: 283_000, interval_km: 60_000)
      end
      let!(:stranger) { create(:vehicle_component_change, tenant: other_tenant, plate: 'ZZZ9Z99') }

      scenario 'lists the changes from the maintenance menu' do
        visit root_path
        within('.sidebar-desktop') { click_on 'Trocas na estrada' }

        expect(page).to have_current_path(vehicle_component_changes_path)
        expect(VehicleComponentChange.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Placa', 'Item', 'Data da troca', 'KM na troca', 'Intervalo (km)', 'Próxima troca (km)', 'Custo', 'Ações'],
            ['RHJ4E07', 'Óleo', '23/11/2026', '462.512 km', '40.000 km', '502.512 km', '-', ''],
            ['TBR2J02', 'Filtro de Arla', '19/11/2026', '283.000 km', '60.000 km', '343.000 km', '-', ''],
          ],
        )
        expect(page).to have_no_text('ZZZ9Z99')
      end

      scenario 'filters the changes by plate and item' do
        visit vehicle_component_changes_path
        fill_in 'Placa', with: 'tbr2'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['TBR2J02'])

        visit vehicle_component_changes_path(component_type: 'oil')

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['RHJ4E07'])
      end

      scenario 'updates a change' do
        visit vehicle_component_changes_path
        within("#vehicle_component_change_#{oil.id}") { click_on 'Alterar' }
        fill_in 'KM na troca', with: '462600'

        expect { click_on 'Salvar Alterações' }.not_to change(VehicleComponentChange, :count)

        expect(page).to have_text('Troca atualizada com sucesso.')
        expect(oil.reload).to have_attributes(odometer_km: 462_600, interval_km: 40_000)
      end

      scenario 'does not edit a change of another tenant' do
        visit edit_vehicle_component_change_path(stranger)

        expect(page.status_code).to eq(404)
      end
    end

    context 'when changes came from the Atua expenses' do
      let!(:oil_expense) do
        create(:atua_expense, tenant:, plate: 'TBR2J02', history_code: 512, history_name: 'TROCA DE OLEO', total_cents: 485_717,
                              posted_on: Date.new(2026, 11, 25), description: 'O.S.:282034-PLACA:TBR2J02-KM: 283275 ATRASO NOS PAGAMENTOS')
      end
      let!(:battery_expense) do
        create(:atua_expense, tenant:, plate: 'RHJ4E07', history_code: 330, history_name: 'BATERIA VEICULOS', total_cents: 287_000,
                              posted_on: Date.new(2026, 11, 26), description: 'PLACA RHJ1G06 BATERIA')
      end
      let!(:manual) do
        create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :oil, changed_on: Date.new(2026, 11, 10), odometer_km: 462_000)
      end

      before { Atua::SaveComponentChangesCommand.call(tenant) }

      scenario 'lists the cost and marks the estimated odometer to be reviewed' do
        visit vehicle_component_changes_path

        expect(VehicleComponentChange.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Placa', 'Item', 'Data da troca', 'KM na troca', 'Intervalo (km)', 'Próxima troca (km)', 'Custo', 'Ações'],
            ['RHJ4E07', 'Bateria', '26/11/2026', '462.000 km KM a conferir', '0 km', '462.000 km', 'R$ 2.870,00', ''],
            ['TBR2J02', 'Óleo', '25/11/2026', '283.275 km', '40.000 km', '323.275 km', 'R$ 4.857,17', ''],
            ['RHJ4E07', 'Óleo', '10/11/2026', '462.000 km', '40.000 km', '502.000 km', '-', ''],
          ],
        )
      end

      scenario 'filters the changes by their origin' do
        visit vehicle_component_changes_path
        select 'Despesa do Atua', from: 'Origem'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows.drop(1).map { |row| row.first(2) }).to eq([%w[RHJ4E07 Bateria], %w[TBR2J02 Óleo]])

        select 'Registrada no sistema', from: 'Origem'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows.drop(1).map { |row| row.first(2) }).to eq([%w[RHJ4E07 Óleo]])
      end

      scenario 'clears the review mark once the odometer is corrected' do
        battery = battery_expense.vehicle_component_change

        visit vehicle_component_changes_path
        within("#vehicle_component_change_#{battery.id}") { click_on 'Alterar' }
        fill_in 'KM na troca', with: '462800'
        fill_in 'Intervalo (km)', with: '150000'

        expect { click_on 'Salvar Alterações' }.not_to change(VehicleComponentChange, :count)

        expect(page).to have_text('Troca atualizada com sucesso.')
        expect(battery.reload).to have_attributes(odometer_km: 462_800, interval_km: 150_000, odometer_review_at: nil, atua_expense: battery_expense)
        expect(page).to have_no_text('KM a conferir')
      end
    end

    scenario 'registers a change of a tractor', :js do
      visit vehicle_component_changes_path
      click_on 'Nova Troca'

      within('#plate_select') do
        find('.select2-trigger').click
        find('.select2-option', text: 'TBR2J02').click
      end
      select 'Filtro de Arla', from: 'Item'
      fill_in 'Data da troca', with: Date.new(2026, 11, 23)
      fill_in 'KM na troca', with: '283000'
      fill_in 'Intervalo (km)', with: '60000'
      fill_in 'Observação', with: 'Trocado em Uberaba'

      expect { click_on 'Registrar Troca' }.to change(VehicleComponentChange, :count).by(1)

      expect(page).to have_text('Troca registrada com sucesso.')
      expect(VehicleComponentChange.last).to have_attributes(tenant:, plate: 'TBR2J02', component_type: 'arla_filter', changed_on: Date.new(2026, 11, 23),
                                                             odometer_km: 283_000, interval_km: 60_000, notes: 'Trocado em Uberaba',
                                                             created_by: owner)
    end

    scenario 'opens the new change form without a suggested interval until a plate is chosen' do
      visit new_vehicle_component_change_path

      expect(page).to have_select('Item', selected: 'Óleo')
      expect(find_field('Intervalo (km)').value).to be_blank
      expect(page).to have_text('Em branco, repete o intervalo da última troca do item nesta placa. Sem troca anterior, o óleo usa 40.000 km.')
    end

    scenario 'shows why the arla filter of another brand is refused' do
      visit new_vehicle_component_change_path

      find('input[name="vehicle_component_change[plate]"]', visible: false).set('RHJ4E07')
      select 'Filtro de Arla', from: 'Item'
      fill_in 'KM na troca', with: '462512'
      fill_in 'Intervalo (km)', with: '60000'

      expect { click_on 'Registrar Troca' }.not_to change(VehicleComponentChange, :count)

      expect(page).to have_text('Item só pode ser registrado em cavalos Mercedes-Benz')
    end

    context 'when another tenant has a tractor' do
      let!(:stranger_tractor) do
        create(:atua_vehicle, tenant: other_tenant, plate: 'ZZZ9Z99', category: 'Caminhão / Cavalo', ownership: 'Próprio')
      end

      scenario 'does not register a change of a vehicle of another tenant' do
        expect do
          page.driver.submit :post, vehicle_component_changes_path,
                             { vehicle_component_change: { plate: stranger_tractor.plate, component_type: 'oil', changed_on: '2026-11-20',
                                                           odometer_km: '1000' } }
        end.not_to change(VehicleComponentChange, :count)

        expect(page.status_code).to eq(422)
      end
    end

    context 'when the owner registered a change' do
      let!(:oil) do
        create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 23), odometer_km: 462_512, created_by: owner)
      end

      scenario 'exports the changes to a spreadsheet', :xlsx_service do
        visit vehicle_component_changes_path(format: :xlsx)

        expect(page.response_headers['Content-Disposition']).to include("trocas-na-estrada-#{Date.current.iso8601}.xlsx")
        expect(downloaded_xlsx_rows).to eq(
          [
            ['Placa', 'Item', 'Data da troca', 'KM na troca', 'Intervalo (km)', 'Observação', 'Registrado por', 'Criado em', 'Atualizado em',
             'KM a conferir desde', 'Próxima troca (km)', 'Custo'],
            [oil.plate, 'Óleo', Date.new(2026, 11, 23), 462_512, 40_000, nil, 'Bruna Dona', Time.utc(2026, 12, 2, 10),
             Time.utc(2026, 12, 2, 10), nil, 502_512, nil],
          ],
        )
      end
    end

    context 'when the screen is opened on a phone', :js do
      let!(:oil) { create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', changed_on: Date.new(2026, 11, 23)) }

      scenario 'keeps the essential columns and fits the screen' do
        use_mobile_screen
        visit vehicle_component_changes_path

        expect(html_table_to_rows).to eq([['PLACA', 'ITEM', 'DATA DA TROCA', 'AÇÕES'], ['RHJ4E07', 'Óleo', '23/11/2026', '']])
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end
  end

  context 'when a user can only read the changes', flipper: :maintenance do
    let!(:reader) { create(:user, tenant:) }

    before do
      create(:access, user: reader, resource:, reads: true)
      create(:access, user: reader, resource: maintenance_resource, reads: true)
      create(:vehicle_component_change, tenant:, plate: 'RHJ4E07')
      login_as(reader, scope: :user)
    end

    scenario 'sees the changes without the options to register or change them' do
      visit vehicle_component_changes_path

      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['RHJ4E07'])
      expect(page).to have_no_link('Nova Troca')
      expect(page).to have_no_css("#vehicle_component_change_#{VehicleComponentChange.last.id} a")

      visit new_vehicle_component_change_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end
  end
end
