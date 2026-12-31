require 'rails_helper'

describe 'Vehicle stops' do
  before do
    travel_to Time.zone.local(2026, 12, 14, 9)
    login_as(user, scope: :user)
  end

  let!(:tenant) { create(:tenant) }
  let!(:resource) { create(:resource, name: 'Programação de embarques', slug: 'cargo_shipments') }
  let!(:user) { create(:user, tenant:, name: 'JAQUE', user_type: :owner) }
  let!(:truck) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07') }

  context 'when there are stops' do
    let!(:loading) do
      create(:vehicle_stop, :classified, tenant:, arrived_at: Time.zone.local(2026, 12, 12, 7), left_at: Time.zone.local(2026, 12, 12, 10, 20))
    end
    let!(:unloading) do
      create(:vehicle_stop, :classified, tenant:, plate: 'BBB1B01', kind_type: 'unloading', precision_type: 'city', customer_name: 'GERDAU',
                                         city: 'Rio de Janeiro', state: 'RJ', arrived_at: Time.zone.local(2026, 12, 14, 5), left_at: nil)
    end
    let!(:adjusted) do
      create(:vehicle_stop, :classified, tenant:, customer_name: 'ARCELOR', kind_type: 'unloading', adjusted_by: user, adjusted_at: Time.current,
                                         arrived_at: Time.zone.local(2026, 12, 10, 8), left_at: Time.zone.local(2026, 12, 11, 10, 5))
    end
    let!(:old) { create(:vehicle_stop, :classified, tenant:, arrived_at: Time.zone.local(2026, 11, 1, 8), left_at: Time.zone.local(2026, 11, 1, 9)) }
    let!(:unknown) { create(:vehicle_stop, tenant:, plate: 'CCC1C01') }
    let!(:other_tenant_stop) { create(:vehicle_stop, :classified) }

    scenario 'lists the stops of the last 30 days with the averages' do
      visit cargo_shipments_path
      within('#cargo_shipment_tabs') { click_on 'Tempos' }

      expect(page).to have_current_path(vehicle_stops_path)
      expect(VehicleStop.count).to eq(6)
      expect(html_table_to_rows).to eq(
        [
          ['Cliente', 'Placa', 'Chegada', 'Saída', 'Tempo', 'Precisão', 'Ações'],
          ['GERDAU Rio de Janeiro - RJ BBB1B01 · 14/12/2026 05:00', 'BBB1B01', '14/12/2026 05:00', 'No local', '4h00 Descarga', 'Aproximado (cidade)', ''],
          ['USIMINAS Ipatinga - MG RHJ4E07 · 12/12/2026 07:00', 'RHJ4E07', '12/12/2026 07:00', '12/12/2026 10:20', '3h20 Embarque', 'No endereço', ''],
          ['ARCELOR Ipatinga - MG RHJ4E07 · 10/12/2026 08:00', 'RHJ4E07', '10/12/2026 08:00', '11/12/2026 10:05', '26h05 Descarga',
           'Ajuste manual JAQUE', ''],
        ],
      )
      expect(find_by_id('vehicle_stop_counters').text.squish).to eq('Paradas 3 Tempo médio no embarque 3h20 Tempo médio na descarga 26h05')
    end

    scenario 'filters and sorts the stops' do
      visit vehicle_stops_path(sort: 'duration', direction: 'desc')
      expect(VehicleStop.count).to eq(6)
      expect(html_table_to_rows.map { |row| row.values_at(1, 2, 4) }).to eq(
        [
          %w[Placa Chegada Tempo],
          ['RHJ4E07', '10/12/2026 08:00', '26h05 Descarga'],
          ['BBB1B01', '14/12/2026 05:00', '4h00 Descarga'],
          ['RHJ4E07', '12/12/2026 07:00', '3h20 Embarque'],
        ],
      )

      within('#filtersModal') do
        fill_in 'Chegada de', with: '2026-10-01'
        fill_in 'Cliente', with: 'usiminas'
        fill_in 'Placa', with: 'rhj-4e07'
        select 'Embarque', from: 'Tipo'
        click_on 'Aplicar'
      end

      expect(html_table_to_rows).to eq(
        [
          ['Cliente', 'Placa', 'Chegada', 'Saída', 'Tempo', 'Precisão', 'Ações'],
          ['USIMINAS Ipatinga - MG RHJ4E07 · 12/12/2026 07:00', 'RHJ4E07', '12/12/2026 07:00', '12/12/2026 10:20', '3h20 Embarque', 'No endereço', ''],
          ['USIMINAS Ipatinga - MG RHJ4E07 · 01/11/2026 08:00', 'RHJ4E07', '01/11/2026 08:00', '01/11/2026 09:00', '1h00 Embarque', 'No endereço', ''],
        ],
      )
    end

    scenario 'exports the stops of the filter', :xlsx_service do
      visit vehicle_stops_path(format: :xlsx, kind: 'loading')

      expect(downloaded_xlsx_records.map { |record| record.values_at('Placa', 'Tipo', 'Cliente', 'Tempo (horas)') }).to eq([['RHJ4E07', 'Embarque', 'USIMINAS', 3.33]])
    end

    scenario 'adjusts a stop' do
      visit vehicle_stops_path
      within("#vehicle_stop_#{loading.id}") { click_link 'Ajustar' }
      fill_in 'Saída', with: '2026-12-12T12:00'

      expect { click_on 'Salvar Alterações' }.not_to change(VehicleStop, :count)

      expect(page).to have_text('Tempo ajustado com sucesso.')
      expect(loading.reload).to have_attributes(arrived_at: Time.zone.local(2026, 12, 12, 7), left_at: Time.zone.local(2026, 12, 12, 12), adjusted_by: user,
                                                adjusted_at: Time.current)
    end

    scenario 'does not open the adjustment of an ongoing stop' do
      visit edit_vehicle_stop_path(unloading)

      expect(page.status_code).to eq(404)
    end

    scenario 'does not open the adjustment of a stop of another tenant' do
      visit edit_vehicle_stop_path(other_tenant_stop)

      expect(page.status_code).to eq(404)
    end

    scenario 'keeps the customer, the arrival and the time on a phone', :js do
      use_mobile_screen
      visit vehicle_stops_path

      within("#vehicle_stop_#{loading.id}") do
        expect(page).to have_text('RHJ4E07 · 12/12/2026 07:00')
        expect(page).to have_text('3h20')
        expect(page).to have_no_text('No endereço')
      end
      expect(page.evaluate_script("(table => table.scrollWidth <= table.clientWidth)(document.querySelector('#vehicle_stops .table-responsive'))")).to be(true)
    end

    context 'with an operator that only reads the shipments' do
      let!(:user) { create(:user, tenant:, user_type: :operator) }
      let!(:access) { create(:access, user:, resource:, reads: true) }

      scenario 'sees the stops and cannot change them' do
        visit vehicle_stops_path

        expect(VehicleStop.count).to eq(6)
        expect(html_table_to_rows.map(&:second)).to eq(%w[Placa BBB1B01 RHJ4E07 RHJ4E07])
        expect(page).to have_no_link('Ajustar')
        expect(page).to have_no_link('Incluir tempo')

        page.driver.submit :patch, vehicle_stop_path(loading), { vehicle_stop: { customer_name: 'X' } }
        expect(loading.reload.customer_name).to eq('USIMINAS')
      end
    end
  end

  context 'when the recipient of the trip is not in the destination city of the document' do
    let!(:recipient) { create(:atua_customer, tenant:, name: 'EMPORIO DO TRIGO', street: 'Rua da Nota', city: 'Nova Iguaçu', state: 'RJ') }
    let!(:manifest) { create(:atua_manifest, tenant:, plate: 'RHJ4E07', trip_started_at: Time.zone.local(2026, 12, 12, 12), closed_at: nil) }
    let!(:document) do
      create(:atua_transport_document, tenant:, recipient_code: recipient.code, destination_city: 'Rio de Janeiro', destination_state: 'RJ')
    end
    let!(:manifest_document) { create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number) }
    let!(:location) do
      create(:location, lookup_key: Location.lookup_key_for(street: 'Rua da Nota', city: 'Nova Iguaçu', state: 'RJ'), street: 'Rua da Nota',
                        city: 'Nova Iguaçu', state: 'RJ', latitude: -22.75, longitude: -43.45, precision_type: 'address')
    end
    let!(:stop) do
      create(:vehicle_stop, tenant:, arrived_at: Time.zone.local(2026, 12, 13, 12), left_at: Time.zone.local(2026, 12, 13, 15),
                            address: 'Rua D, Nova Iguaçu - RJ', latitude: -22.75, longitude: -43.45)
    end

    before { VehicleStops::ClassifyCommand.call(tenant, client: instance_double(Tomtom::Client)) }

    scenario 'shows the arrival at the address of the recipient' do
      visit vehicle_stops_path

      expect(VehicleStop.count).to eq(1)
      expect(html_table_to_rows).to eq(
        [
          ['Cliente', 'Placa', 'Chegada', 'Saída', 'Tempo', 'Precisão', 'Ações'],
          ['EMPORIO DO TRIGO Nova Iguaçu - RJ RHJ4E07 · 13/12/2026 12:00', 'RHJ4E07', '13/12/2026 12:00', '13/12/2026 15:00', '3h00 Descarga',
           'No endereço', ''],
        ],
      )
    end
  end

  context 'when there is no stop' do
    scenario 'includes one by hand' do
      visit vehicle_stops_path
      expect(VehicleStop.count).to eq(0)
      expect(page).to have_text('Nenhuma parada encontrada para este filtro.')
      click_on 'Incluir tempo'

      select 'RHJ4E07', from: 'Placa'
      select 'Descarga', from: 'Tipo'
      fill_in 'Cliente', with: 'GERDAU'
      fill_in 'Chegada', with: '2026-12-13T08:00'
      fill_in 'Saída', with: '2026-12-13T07:00'
      expect { click_on 'Incluir Tempo' }.not_to change(VehicleStop, :count)
      expect(page).to have_text('Saída deve ser posterior à chegada')

      fill_in 'Saída', with: '2026-12-13T11:30'
      expect { click_on 'Incluir Tempo' }.to change(VehicleStop, :count).by(1)

      expect(page).to have_text('Tempo incluído com sucesso.')
      expect(VehicleStop.last).to have_attributes(
        tenant:, plate: 'RHJ4E07', kind_type: 'unloading', customer_name: 'GERDAU', arrived_at: Time.zone.local(2026, 12, 13, 8),
        left_at: Time.zone.local(2026, 12, 13, 11, 30), source_type: 'manual', adjusted_by: user
      )
    end
  end

  context 'when the form is opened on a phone', :js do
    before { use_mobile_screen(width: 360) }

    scenario 'stacks the fields without scrolling sideways' do
      visit new_vehicle_stop_path

      expect(page).to have_field('Saída')
      lefts, tops = %w[Placa Tipo Cliente Chegada Saída].map { |label| find_field(label).rect.values_at('x', 'y').map(&:round) }.transpose
      expect(lefts.uniq.size).to eq(1)
      expect(tops).to eq(tops.uniq.sort)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when there are more stops than a page holds' do
    let!(:stops) { create_list(:vehicle_stop, Kaminari.config.default_per_page + 1, :classified, tenant:) }

    scenario 'pages the stops' do
      visit vehicle_stops_path(page: 2)

      expect(VehicleStop.count).to eq(stops.size)
      expect(page).to have_css('#vehicle_stops tbody tr', count: 1)
    end
  end

  context 'without access to the shipments' do
    let!(:user) { create(:user, tenant:, user_type: :operator) }

    scenario 'does not open the tab' do
      visit vehicle_stops_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
    end
  end
end
