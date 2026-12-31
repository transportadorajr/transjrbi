require 'rails_helper'

describe 'Fleet positions' do
  before do
    travel_to Time.zone.local(2026, 12, 14, 9)
    login_as(user, scope: :user)
  end

  let!(:tenant) { create(:tenant) }
  let!(:resource) { create(:resource, name: 'Programação de embarques', slug: 'cargo_shipments') }
  let!(:user) { create(:user, tenant:, user_type: :owner) }
  let!(:job_position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:rio) { create(:macro_region, tenant:, name: 'RIO CAPITAL', state: 'RJ', city_names: ['Rio de Janeiro']) }
  let!(:rio_city) { tenant.cities.find_by!(name: 'Rio de Janeiro') }
  let!(:rodotrem) { create(:truck_group, tenant:) }

  context 'when there are trucks on the road and at the base' do
    let!(:carioca) { create(:employee, tenant:, name: 'CARIOCA', legal_id: nil, job_position:, driver: create(:driver, tenant:, code: 501)) }
    let!(:pato) { create(:employee, tenant:, name: 'PATO', legal_id: nil, job_position:, driver: create(:driver, tenant:, code: 502)) }
    let!(:trips) do
      [501, 502].map { |code| create_fleet_trip(tenant, code, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 12)) }
    end
    let!(:parked) { create(:atua_vehicle, tenant:, plate: 'PAR1A11') }
    let!(:positions) do
      [
        create(:vehicle_position, tenant:, plate: 'AAA1A01', movement_status: 'M', remaining_distance_meters: 320_000,
                                  estimated_arrival_at: Time.zone.local(2026, 12, 15, 18)),
        create(:vehicle_position, tenant:, plate: 'PAR1A11', address: 'Rua Padre Luiz, Cascavel - PR', recorded_at: 3.hours.ago,
                                  reference: 'em Base Transportadora Jr, Cascavel, Pr'),
      ]
    end
    let!(:next_shipment) do
      create(:cargo_shipment, tenant:, origin_city: rio_city, customer_name: 'USIMINAS', employee: pato, plate: 'AAA1A02',
                              loading_on: Date.new(2026, 12, 17), freight_rate_type: 'full', freight_total_cents: 987_600)
    end
    let!(:open_shipment) { create(:cargo_shipment, tenant:, origin_city: rio_city, customer_name: 'GERDAU', loading_on: Date.new(2026, 12, 16)) }

    scenario 'lists every truck with its position and whether it has the next shipment' do
      visit cargo_shipments_path
      within('#cargo_shipment_tabs') { click_on 'Frota agora' }

      expect(page).to have_current_path(fleet_positions_path)
      expect(VehiclePosition.count).to eq(2)
      expect(Atua::Manifest.count).to eq(2)
      expect(html_table_to_rows(table: find('#fleet_positions table'))).to eq(
        [
          ['Motorista', 'Posição atual', 'Previsão', 'Situação', 'Próxima carga', 'Ações'],
          ['Sem motorista PAR1A11 Na base', 'Na base · Cascavel - PR Posição de 14/12/2026 06:00 Sinal atrasado Sem carga', '',
           'Na base', 'Sem carga', ''],
          ['CARIOCA AAA1A01 · Rodotrem Em viagem', 'Mandaguari - PR · faltam 320 km Posição de 14/12/2026 09:00 Andando Sem carga',
           'Rio de Janeiro - RJ 15/12/2026 18:00', 'Em viagem', 'Sem carga', ''],
          ['PATO AAA1A02 · Rodotrem Em viagem', 'Sem rastreador USIMINAS em 17/12/2026', 'Rio de Janeiro - RJ Sem previsão', 'Em viagem', 'USIMINAS em 17/12/2026', ''],
        ],
      )
      expect(page).to have_no_text('9.876')
      expect(find_by_id('fleet_position_counters').text.squish)
        .to eq('Caminhões 3 Sem carga 2 Com carga 1 Em viagem 2 Na base 1')
      expect(page).to have_css('[data-controller~="auto-refresh"]')
    end

    context 'when a truck is unloading' do
      let!(:stop) do
        create(:vehicle_stop, :classified, tenant:, plate: 'AAA1A01', kind_type: 'unloading', arrived_at: Time.zone.local(2026, 12, 14, 5, 40), left_at: nil)
      end

      scenario 'shows for how long it has been there' do
        visit fleet_positions_path

        expect(find_by_id('fleet_position_AAA1A01')).to have_text('Na descarga há 3h20')
        expect(find_by_id('fleet_position_PAR1A11')).to have_no_text('Na descarga')
      end
    end

    scenario 'filters the trucks and the counters, keeping the sort' do
      visit fleet_positions_path(sort: 'driver', direction: 'desc')
      expect(all('#fleet_positions tbody tr').pluck(:id)).to eq(%w[fleet_position_AAA1A02 fleet_position_AAA1A01 fleet_position_PAR1A11])

      within('#filtersModal') do
        select 'Sem próxima carga', from: 'Próxima carga'
        select 'Em viagem', from: 'Situação'
        select 'RIO CAPITAL', from: 'Região'
        click_on 'Aplicar'
      end

      expect(all('#fleet_positions tbody tr').pluck(:id)).to eq(%w[fleet_position_AAA1A01])
      expect(find_by_id('fleet_position_counters').text.squish).to start_with('Caminhões 1 Sem carga 1 Com carga 0')
      expect(page).to have_field('sort', type: :hidden, with: 'driver')

      visit fleet_positions_path(search: 'inexistente')
      expect(page).to have_text('Nenhum caminhão encontrado para este filtro.')
    end

    scenario 'forwards a shipment to a truck without one', :js do
      visit fleet_positions_path
      within('#fleet_position_AAA1A01') { click_link 'Encaminhar carga' }

      within('#cargo_shipment_forwarding_modal') do
        expect(page).to have_field('Placa do cavalo', with: 'AAA1A01')
        select '16/12/2026 · GERDAU · São Paulo - SP', from: 'Carga'
        fill_in 'Placa da carreta', with: 'bbb-2b22'
        click_on 'Encaminhar'
      end

      expect(page).to have_text('Carga de GERDAU encaminhada com sucesso.')
      expect(page).to have_current_path(fleet_positions_path)
      expect(open_shipment.reload).to have_attributes(employee: carioca, plate: 'AAA1A01', trailer_plate: 'BBB2B22', status: :forwarded)
      within('#fleet_position_AAA1A01') do
        expect(page).to have_text('GERDAU em 16/12/2026')
        expect(page).to have_no_link('Encaminhar carga')
      end
    end

    scenario 'keeps the position and the shipment of the trucks on a phone', :js do
      use_mobile_screen
      visit fleet_positions_path

      within('#fleet_position_AAA1A02') do
        expect(page).to have_text('Sem rastreador')
        expect(page).to have_text('USIMINAS em 17/12/2026', count: 1)
        expect(page).to have_text('Em viagem', count: 1)
        expect(page).to have_no_text('Rio de Janeiro')
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      expect(page.evaluate_script("(table => table.scrollWidth <= table.clientWidth)(document.querySelector('#fleet_positions .table-responsive'))")).to be(true)
    end

    scenario 'exports the trucks of the filter', :xlsx_service do
      visit fleet_positions_path(format: :xlsx, situation: 'on_trip')

      expect(downloaded_xlsx_records.map { |record| record.values_at('Motorista', 'Placa', 'Movimento', 'Destino', 'Próxima carga') }).to eq(
        [['CARIOCA', 'AAA1A01', 'Andando', 'Rio de Janeiro - RJ', nil], ['PATO', 'AAA1A02', nil, 'Rio de Janeiro - RJ', 'USIMINAS']],
      )
    end

    context 'with an operator that only reads the shipments' do
      let!(:user) { create(:user, tenant:, user_type: :operator) }
      let!(:access) { create(:access, user:, resource:, reads: true) }

      scenario 'sees the trucks and cannot forward' do
        visit fleet_positions_path

        expect(page).to have_css('#fleet_positions tbody tr', count: 3)
        expect(page).to have_no_link('Encaminhar carga')
      end
    end
  end

  context 'when the destination of the trip has no state' do
    let!(:trip) { create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: nil, started_on: Date.new(2026, 12, 12), driver_name: 'CARIOCA') }
    let!(:truck) { create(:atua_vehicle, tenant:, plate: 'AAA1A01') }
    let!(:position) { create(:vehicle_position, tenant:, plate: 'AAA1A01', estimated_arrival_at: Time.zone.local(2026, 12, 15, 18)) }

    scenario 'still shows the city and the expected arrival' do
      visit fleet_positions_path

      expect(Atua::Manifest.count).to eq(1)
      expect(html_table_to_rows(table: find('#fleet_positions table')).last[2]).to eq('Rio de Janeiro - 15/12/2026 18:00')
    end
  end

  context 'when a free driver has the last truck parked' do
    let!(:carioca) { create(:employee, tenant:, name: 'CARIOCA', legal_id: nil, job_position:, driver: create(:driver, tenant:, code: 501)) }
    let!(:truck) { create(:atua_vehicle, tenant:, plate: 'PAR1A11') }
    let!(:position) { create(:vehicle_position, tenant:, plate: 'PAR1A11') }
    let!(:trip) do
      create_fleet_trip(tenant, 501, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 8), plate: 'PAR1A11')
        .tap { |manifest| manifest.update!(closed_at: Time.zone.local(2026, 12, 11, 18)) }
    end
    let!(:open_shipment) { create(:cargo_shipment, tenant:, origin_city: rio_city, customer_name: 'GERDAU', loading_on: Date.new(2026, 12, 16)) }

    scenario 'suggests the plate of the truck in the forwarding', :js do
      visit fleet_positions_path
      within('#fleet_position_PAR1A11') { click_link 'Encaminhar carga' }

      within('#cargo_shipment_forwarding_modal') { expect(page).to have_field('Placa do cavalo', with: 'PAR1A11') }
    end
  end

  context 'when there are more trucks than a page holds' do
    let!(:trucks) { create_list(:atua_vehicle, Kaminari.config.default_per_page + 1, tenant:) }
    let!(:positions) { trucks.map { |truck| create(:vehicle_position, tenant:, plate: truck.plate) } }

    scenario 'pages the trucks keeping the filter' do
      visit fleet_positions_path(shipment: 'without', page: 2)

      expect(VehiclePosition.count).to eq(trucks.size)
      expect(page).to have_css('#fleet_positions tbody tr', count: 1)
      expect(page).to have_css('#fleet_positions .pagination a[href*="shipment=without"]')
    end
  end

  context 'without access to the shipments' do
    let!(:user) { create(:user, tenant:, user_type: :operator) }

    scenario 'does not open the tab' do
      visit fleet_positions_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_css('#fleet_positions')
    end
  end
end
