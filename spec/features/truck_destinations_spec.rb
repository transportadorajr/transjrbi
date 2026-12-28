require 'rails_helper'

describe 'Truck destinations' do
  before do
    travel_to Time.zone.local(2026, 12, 14, 9)
    login_as(user, scope: :user)
  end

  let!(:tenant) { create(:tenant) }
  let!(:resource) { create(:resource, name: 'Programação de embarques', slug: 'cargo_shipments') }
  let!(:user) { create(:user, tenant:, user_type: :owner) }
  let!(:position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:rio) { create(:macro_region, tenant:, name: 'RIO CAPITAL', state: 'RJ', city_names: ['Rio de Janeiro']) }
  let!(:north) { create(:macro_region, tenant:, name: 'NORTE DO PARANÁ', state: 'PR', city_names: ['Maringá']) }
  let!(:rodotrem) { create(:truck_group, tenant:, plates: %w[RHJ4E07]) }
  let!(:maringa) { tenant.cities.find_by!(name: 'Maringá') }
  let!(:rio_city) { tenant.cities.find_by!(name: 'Rio de Janeiro') }
  let!(:carioca) { create(:employee, tenant:, name: 'CARIOCA', legal_id: nil, job_position: position, driver: create(:driver, tenant:, code: 501)) }
  let!(:pato) { create(:employee, tenant:, name: 'PATO', legal_id: nil, job_position: position, driver: create(:driver, tenant:, code: 502)) }

  context 'when trucks are going to more than one region' do
    let!(:to_rio) do
      create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'GERDAU', destination_city: 'Rio de Janeiro', destination_state: 'RJ',
                              employee: carioca, plate: 'RHJ4E07', delivery_on: Date.new(2026, 12, 16), freight_rate_type: 'full',
                              freight_total_cents: 987_600)
    end
    let!(:back) do
      create(:cargo_shipment, tenant:, origin_city: rio_city, customer_name: 'USIMINAS', destination_city: 'Maringá', destination_state: 'PR',
                              employee: carioca, plate: 'RHJ4E07', loading_on: Date.new(2026, 12, 17), delivery_on: Date.new(2026, 12, 19))
    end
    let!(:open_from_rio) { create(:cargo_shipment, tenant:, origin_city: rio_city, customer_name: 'CARGA DO RIO', loading_on: Date.new(2026, 12, 17)) }
    let!(:trip) { create_fleet_trip(tenant, 502, city: 'Rio de Janeiro', state: 'RJ', started_on: Date.new(2026, 12, 13)) }

    scenario 'shows the regions, opens the trucks of one and goes to its open shipments' do
      visit cargo_shipments_path
      within('#cargo_shipment_tabs') { click_on 'Onde estarão' }

      expect(page).to have_current_path(truck_destinations_path)
      expect(CargoShipment.count).to eq(3)
      expect(page).to have_no_text('9.876')
      within("#region_#{rio.id}") do
        expect(page).to have_text('Rodotrem: 1')
        expect(page).to have_text('16/12: 1')
        expect(page).to have_text('Todos com carga de volta')
        expect(page).to have_text('1 sem previsão')
      end
      within("#region_#{north.id}") { expect(page).to have_text('1 sem carga de volta') }
      within('#undated_trucks') { expect(page).to have_text('PATO') }

      click_link 'RIO CAPITAL'
      expect(html_table_to_rows(table: find('#truck_destinations table'))).to eq(
        [
          ['Motorista', 'Tipo de conjunto', 'Destino', 'Previsão', 'Carga de volta'],
          ['CARIOCA RHJ4E07 USIMINAS em 17/12/2026', 'Rodotrem', 'Rio de Janeiro - RJ', '16/12/2026 Carregamento em 14/12/2026', 'USIMINAS em 17/12/2026'],
        ],
      )

      click_link 'Ver todas as regiões'
      expect(page).to have_css('#truck_destinations tbody tr', count: 2)

      click_link 'Ver 1 carga aberta na região'
      expect(page).to have_css('#cargo_shipment_forwardings tbody tr', count: 1, text: 'CARGA DO RIO')
    end

    scenario 'filters by period and truck group and rejects an invalid period' do
      visit truck_destinations_path
      within('#filtersModal') do
        fill_in 'Chegada de', with: '2026-12-18'
        fill_in 'Chegada até', with: '2026-12-20'
        select 'Rodotrem', from: 'Tipo de conjunto'
        click_on 'Aplicar'
      end
      expect(page).to have_css('#truck_destinations tbody tr', count: 1, text: 'Maringá - PR')

      visit truck_destinations_path(start_date: '2026-12-18', end_date: '2026-12-10')
      expect(page).to have_current_path(truck_destinations_path)
      expect(page).to have_text('Chegada até não pode ser anterior à data inicial')
    end

    scenario 'sorts the trucks by the header and keeps the sort in the filters' do
      visit truck_destinations_path
      within('#truck_destinations') { 2.times { click_link 'Previsão' } }

      expect(page).to have_current_path(truck_destinations_path(sort: 'arrival', direction: 'desc'), ignore_query: false)
      expect(html_table_to_rows(table: find('#truck_destinations table')).drop(1).map(&:third)).to eq(['Maringá - PR', 'Rio de Janeiro - RJ'])
      expect(page).to have_field('sort', type: :hidden, with: 'arrival')

      within('#undated_trucks') { click_link 'Motorista' }
      expect(page).to have_css('#undated_trucks th[aria-sort="ascending"]', text: 'Motorista')
      expect(page).to have_css('#truck_destinations th[aria-sort="descending"]', text: 'Previsão')
    end

    scenario 'exports every truck, dated or not', :xlsx_service do
      visit truck_destinations_path(format: :xlsx)

      expect(downloaded_xlsx_records.map { |record| record.values_at('Motorista', 'Região', 'Atrasada', 'Carga de volta') }).to eq(
        [['CARIOCA', 'RIO CAPITAL', 'Não', 'USIMINAS em 17/12/2026'], ['CARIOCA', 'NORTE DO PARANÁ', 'Não', nil], ['PATO', 'RIO CAPITAL', 'Não', nil]],
      )
    end

    scenario 'fits the phone', :js do
      use_mobile_screen
      visit truck_destinations_path

      expect(page).to have_css("#region_#{rio.id}")
      expect(page).to have_css('#truck_destinations tbody', text: 'USIMINAS em 17/12/2026')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when there are more trucks than a page holds' do
    let!(:shipments) do
      create_list(:cargo_shipment, Kaminari.config.default_per_page + 1, tenant:, origin_city: maringa, employee: carioca, delivery_on: Date.new(2026, 12, 16))
    end

    scenario 'pages the trucks keeping the period' do
      visit truck_destinations_path(start_date: '2026-12-15', page: 2)

      expect(CargoShipment.count).to eq(shipments.size)
      expect(page).to have_css('#truck_destinations tbody tr', count: 1)
      expect(page).to have_css('#truck_destinations .pagination a[href*="start_date=2026-12-15"]')
    end
  end

  context 'when there is nothing scheduled' do
    scenario 'shows the empty message' do
      visit truck_destinations_path

      expect(CargoShipment.count).to eq(0)
      expect(page).to have_text('Nenhum caminhão com entrega prevista para este filtro.')
    end
  end

  context 'without access to the shipments' do
    let!(:user) { create(:user, tenant:, user_type: :operator) }

    scenario 'does not open the tab' do
      visit truck_destinations_path

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(page).to have_no_css('#truck_destinations')
    end
  end
end
