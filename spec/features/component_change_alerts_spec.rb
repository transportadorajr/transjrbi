require 'rails_helper'

describe 'Component change alerts', :maintenance do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Alertas de troca', slug: 'component_change_alerts', writable: false) }
  let!(:changes_resource) { create(:resource, name: 'Trocas na estrada', slug: 'vehicle_component_changes') }
  let!(:maintenance_resource) { create(:resource, name: 'Módulo de manutenção', slug: 'maintenance', writable: false) }

  before { travel_to(Time.zone.local(2026, 12, 2, 10)) }

  context 'when the maintenance flag is off' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'does not open the screen' do
      visit component_change_alerts_path

      expect(page.status_code).to eq(404)
    end
  end

  context 'when the owner is signed in', flipper: :maintenance do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when the fleet has registered changes' do
      let!(:scania) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'SCANIA') }
      let!(:mercedes) do
        create(:atua_vehicle, tenant:, plate: 'TBR2J02', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'MERCEDES-BENZ')
      end
      let!(:trailer) { create(:atua_vehicle, tenant:, plate: 'BEV4G50', category: 'Carreta', ownership: 'Próprio') }
      let!(:third_party) { create(:atua_vehicle, tenant:, plate: 'TER1A11', category: 'Caminhão / Cavalo', ownership: 'Terceiro') }
      let!(:stranger) { create(:atua_vehicle, tenant: other_tenant, plate: 'ZZZ9Z99', category: 'Caminhão / Cavalo', ownership: 'Próprio') }

      before do
        create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :oil, changed_on: Date.new(2026, 11, 20),
                                          odometer_km: 462_000, interval_km: 40_000)
        create(:vehicle_component_change, tenant:, plate: 'RHJ4E07', component_type: :battery, changed_on: Date.new(2026, 1, 10),
                                          odometer_km: 400_000, interval_km: 65_000)
        create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :oil, changed_on: Date.new(2026, 11, 23),
                                          odometer_km: 283_000, interval_km: 60_000)
        create(:vehicle_component_change, tenant:, plate: 'TBR2J02', component_type: :arla_filter, changed_on: Date.new(2026, 6, 1),
                                          odometer_km: 225_000, interval_km: 57_500)
        create(:vehicle_component_change, tenant: other_tenant, plate: 'ZZZ9Z99', changed_on: Date.new(2026, 11, 1))
        manifest = create(:atua_manifest, :with_transport_document, tenant:, plate: 'RHJ4E07', issued_on: Date.new(2026, 11, 25),
                                                                    departure_on: Date.new(2026, 11, 25))
        manifest.documents.update_all(calculated_distance_km: 1_000)
        create(:empty_leg, tenant:, plate: 'RHJ4E07', next_manifest_code: manifest.code, distance_km: 200)
      end

      scenario 'shows the remaining kilometers of each tractor from the maintenance menu' do
        visit root_path
        within('.sidebar-desktop') { click_on 'Alertas de troca' }

        expect(page).to have_current_path(component_change_alerts_path)
        expect(page).to have_css('.counter-card', text: "Acima de 5.000 km\n2")
        expect(page).to have_css('.counter-card', text: "Entre 1.000 e 5.000 km\n1")
        expect(page).to have_css('.counter-card', text: "Abaixo de 1.000 km\n1")
        expect(page).to have_css('.counter-card', text: "Sem registro\n1")
        expect(html_table_to_rows).to eq(
          [
            ['Placa', 'Última troca', 'KM atual (estimado)', 'Próxima troca', 'Falta (km)', 'Ações'],
            ['TBR2J02 Filtro de Arla', '225.000 km 01/06/2026', '283.000 km Leitura em 23/11/2026', '282.500 km', '-500 km Vencida', ''],
            ['RHJ4E07 Bateria', '400.000 km 10/01/2026', '463.200 km Leitura em 20/11/2026', '465.000 km', '1.800 km Entre 1.000 e 5.000 km', ''],
            ['RHJ4E07 Óleo', '462.000 km 20/11/2026', '463.200 km Leitura em 20/11/2026', '502.000 km', '38.800 km Acima de 5.000 km', ''],
            ['TBR2J02 Óleo', '283.000 km 23/11/2026', '283.000 km Leitura em 23/11/2026', '343.000 km', '60.000 km Acima de 5.000 km', ''],
            ['TBR2J02 Bateria', '-', '283.000 km Leitura em 23/11/2026', '-', '- Sem registro', ''],
          ],
        )
        expect(page).to have_no_text('BEV4G50')
        expect(page).to have_no_text('TER1A11')
        expect(page).to have_no_text('ZZZ9Z99')
      end

      scenario 'searches a plate and filters the item and the band' do
        visit component_change_alerts_path
        fill_in 'Placa', with: 'rhj4e07'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['RHJ4E07 Bateria', 'RHJ4E07 Óleo'])

        visit component_change_alerts_path(band: 'critical')

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['TBR2J02 Filtro de Arla'])

        visit component_change_alerts_path(component_type: 'oil')

        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['RHJ4E07 Óleo', 'TBR2J02 Óleo'])
      end

      scenario 'registers a change from the alert' do
        visit component_change_alerts_path
        within('#TBR2J02_arla_filter') { click_on 'Registrar troca' }

        expect(page).to have_current_path(new_vehicle_component_change_path(plate: 'TBR2J02', component_type: 'arla_filter'))
        expect(find('input[name="vehicle_component_change[plate]"]', visible: false).value).to eq('TBR2J02')
        expect(page).to have_select('Item', selected: 'Filtro de Arla')
        expect(page).to have_field('Intervalo (km)', with: '57500')
      end

      scenario 'exports the alerts to a spreadsheet', :xlsx_service do
        visit component_change_alerts_path(component_type: 'oil', format: :xlsx)

        expect(page.response_headers['Content-Disposition']).to include("alertas-de-troca-#{Date.current.iso8601}.xlsx")
        expect(downloaded_xlsx_rows).to eq(
          [
            ['Placa', 'Item', 'Data da troca', 'KM na troca', 'KM atual (estimado)', 'Próxima troca (km)', 'Falta (km)', 'Faixa'],
            ['RHJ4E07', 'Óleo', Date.new(2026, 11, 20), 462_000, 463_200, 502_000, 38_800, 'Acima de 5.000 km'],
            ['TBR2J02', 'Óleo', Date.new(2026, 11, 23), 283_000, 283_000, 343_000, 60_000, 'Acima de 5.000 km'],
          ],
        )
      end

      scenario 'fits a phone screen keeping the plate and the remaining kilometers', :js do
        use_mobile_screen
        visit component_change_alerts_path(component_type: 'oil')

        expect(html_table_to_rows).to eq([['PLACA', 'FALTA (KM)', 'AÇÕES'], ['RHJ4E07 Óleo', '38.800 km Acima de 5.000 km', ''],
                                          ['TBR2J02 Óleo', '60.000 km Acima de 5.000 km', '']])
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end
  end

  context 'when a user can only read the alerts', flipper: :maintenance do
    let!(:reader) { create(:user, tenant:) }

    before do
      create(:atua_vehicle, tenant:, plate: 'RHJ4E07', category: 'Caminhão / Cavalo', ownership: 'Próprio', brand: 'SCANIA')
      create(:access, user: reader, resource:, reads: true)
      create(:access, user: reader, resource: maintenance_resource, reads: true)
      login_as(reader, scope: :user)
    end

    scenario 'sees the alerts without the option to register a change' do
      visit component_change_alerts_path

      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['RHJ4E07 Bateria', 'RHJ4E07 Óleo'])
      expect(page).to have_no_link('Registrar troca')
    end
  end
end
