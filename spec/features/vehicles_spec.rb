require 'rails_helper'

describe 'Vehicles' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Veículos', slug: 'vehicles', writable: false) }

  context 'without a signed in user' do
    let!(:vehicle) { create(:atua_vehicle, tenant:) }

    scenario 'redirects the listing to the login screen' do
      visit vehicles_path

      expect(page).to have_current_path(new_user_session_path)
    end

    scenario 'redirects the details to the login screen' do
      visit vehicle_path(vehicle)

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no vehicles' do
      scenario 'shows the empty state message' do
        visit vehicles_path

        expect(Atua::Vehicle.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when there are vehicles' do
      let!(:truck) do
        create(:atua_vehicle, tenant:, plate: 'EXU0F72', brand: 'VOLVO', model: 'FH 540', manufacture_year: 2021, model_year: 2022,
                              category: 'Caminhão / Cavalo', ownership: 'Próprio', driver_code: 760, driver_name: 'JOSE DA SILVA',
                              odometer_km: 462_345, odometer_updated_at: Time.zone.local(2026, 11, 2, 5, 30))
      end
      let!(:trailer) do
        create(:atua_vehicle, tenant:, plate: 'BEV4G50', brand: nil, model: nil, manufacture_year: nil, model_year: nil,
                              category: 'Carreta', ownership: 'Terceiro', driver_code: nil, driver_name: nil)
      end
      let!(:removed) { create(:atua_vehicle, tenant:, plate: 'AGL9451', category: 'Outros', removed_from_atua_at: Time.current) }
      let!(:stranger) { create(:atua_vehicle, tenant: other_tenant, plate: 'ZIZ7D35', category: 'Bitrem') }
      let!(:idle) { create(:atua_vehicle, tenant:, plate: 'QQI0395', category: 'Toco', ownership: 'Agregado') }
      let!(:canceled_only) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07', category: 'Truck', ownership: 'Agregado') }

      before do
        travel_to Time.zone.local(2026, 11, 2, 10)
        create(:atua_transport_document, tenant:, vehicle_code: truck.code, trailer_plate: trailer.plate, issued_at: Time.zone.local(2026, 1, 5, 8))
        create(:atua_transport_document, tenant:, vehicle_code: removed.code, issued_at: Time.zone.local(2026, 3, 1, 8))
        create(:atua_transport_document, tenant: other_tenant, vehicle_code: stranger.code, issued_at: Time.zone.local(2026, 3, 1, 8))
        create(:atua_transport_document, tenant:, vehicle_code: idle.code, issued_at: Time.zone.local(2025, 12, 31, 23))
        create(:atua_transport_document, tenant:, vehicle_code: canceled_only.code, canceled_at: Time.current, issued_at: Time.zone.local(2026, 6, 1, 8))
      end

      scenario 'lists only the vehicles of the tenant with a transport document issued in the current year' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Frota'
          click_on 'Veículos'
        end

        expect(page).to have_current_path(vehicles_path)
        expect(Atua::Vehicle.count).to eq(6)
        expect(page).to have_text('Veículos da Atua com CT-e emitido em 2026.')
        expect(html_table_to_rows).to eq(
          [
            ['Placa', 'Categoria', 'Ano fabricação/modelo', 'Propriedade', 'Motorista', 'Km no Atua', 'Ações'],
            ['BEV4G50 -', 'Carreta', '-', 'Terceiro', '-', '-', ''],
            ['EXU0F72 VOLVO FH 540', 'Caminhão / Cavalo', '2021/2022', 'Próprio', 'JOSE DA SILVA', '462.345 km', ''],
          ],
        )
        expect(page).to have_text('2 registros')
        expect(page).to have_link(href: vehicle_path(truck, return_to: vehicles_path), title: 'Visualizar')
        expect(page).to have_no_text('AGL9451')
        expect(page).to have_no_text('ZIZ7D35')
        expect(page).to have_no_text('QQI0395')
        expect(page).to have_no_text('RHJ4E07')
      end

      context 'when both vehicles have an Atua odometer' do
        before { trailer.update!(odometer_km: 10) }

        scenario 'sorts the vehicles by the Atua odometer from the highest' do
          visit vehicles_path
          within('thead') { click_on 'Km no Atua' }

          expect(page).to have_current_path(vehicles_path(sort: 'odometer_km', direction: 'desc'))
          expect(Atua::Vehicle.count).to eq(6)
          expect(html_table_to_rows).to eq(
            [
              ['Placa', 'Categoria', 'Ano fabricação/modelo', 'Propriedade', 'Motorista', 'Km no Atua', 'Ações'],
              ['EXU0F72 VOLVO FH 540', 'Caminhão / Cavalo', '2021/2022', 'Próprio', 'JOSE DA SILVA', '462.345 km', ''],
              ['BEV4G50 -', 'Carreta', '-', 'Terceiro', '-', '10 km', ''],
            ],
          )

          within('thead') { click_on 'Km no Atua' }

          expect(html_table_to_rows).to eq(
            [
              ['Placa', 'Categoria', 'Ano fabricação/modelo', 'Propriedade', 'Motorista', 'Km no Atua', 'Ações'],
              ['BEV4G50 -', 'Carreta', '-', 'Terceiro', '-', '10 km', ''],
              ['EXU0F72 VOLVO FH 540', 'Caminhão / Cavalo', '2021/2022', 'Próprio', 'JOSE DA SILVA', '462.345 km', ''],
            ],
          )
        end
      end

      scenario 'offers only the categories and ownerships of the vehicles listed in the current year' do
        visit vehicles_path

        expect(page).to have_select('Categoria', options: ['Todos', 'Caminhão / Cavalo', 'Carreta'])
        expect(page).to have_select('Propriedade', options: %w[Todos Próprio Terceiro])
      end

      scenario 'filters the vehicles by plate' do
        visit vehicles_path
        fill_in 'Placa', with: 'exu-0f72'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows).to eq(
          [
            ['Placa', 'Categoria', 'Ano fabricação/modelo', 'Propriedade', 'Motorista', 'Km no Atua', 'Ações'],
            ['EXU0F72 VOLVO FH 540', 'Caminhão / Cavalo', '2021/2022', 'Próprio', 'JOSE DA SILVA', '462.345 km', ''],
          ],
        )
      end

      scenario 'filters the vehicles by category and ownership' do
        visit vehicles_path
        select 'Carreta', from: 'Categoria'
        select 'Terceiro', from: 'Propriedade'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows).to eq(
          [
            ['Placa', 'Categoria', 'Ano fabricação/modelo', 'Propriedade', 'Motorista', 'Km no Atua', 'Ações'],
            ['BEV4G50 -', 'Carreta', '-', 'Terceiro', '-', '-', ''],
          ],
        )
      end

      scenario 'does not show a vehicle removed from Atua' do
        visit vehicle_path(removed)

        expect(page.status_code).to eq(404)
      end

      scenario 'does not show a vehicle of another tenant' do
        visit vehicle_path(stranger)

        expect(page.status_code).to eq(404)
      end

      scenario 'has no route to create a vehicle' do
        expect { page.driver.submit :post, vehicles_path, {} }.not_to change(Atua::Vehicle, :count)

        expect(page.status_code).to eq(404)
      end

      scenario 'has no route to remove a vehicle' do
        expect { page.driver.submit :delete, vehicle_path(truck), {} }.not_to change(Atua::Vehicle, :count)

        expect(page.status_code).to eq(404)
      end

      context 'with the Excel export enabled', :xlsx_service do
        before { truck.update_columns(imported_at: Time.zone.local(2026, 10, 1, 8, 30), created_at: Time.zone.local(2026, 10, 1, 8, 30), updated_at: Time.zone.local(2026, 10, 2, 17, 45)) }

        scenario 'exports every column but the ids of the vehicles listed' do
          visit vehicles_path
          click_on 'Exportar Excel'

          expect(page.response_headers['Content-Type']).to eq(Mime[:xlsx].to_s)
          expect(page.response_headers['Content-Disposition']).to include('attachment', 'filename="veiculos-2026-11-02.xlsx"')
          expect(Atua::Vehicle.count).to eq(6)
          expect(downloaded_xlsx_sheet.default_sheet).to eq('Veículos')
          expect(downloaded_xlsx_rows.first).to eq(
            [
              'Código', 'Placa', 'Categoria', 'Tipo do veículo', 'Código do tipo do veículo', 'Rodado', 'Carroceria', 'Código da marca', 'Marca',
              'Modelo', 'Ano de fabricação', 'Ano do modelo', 'RENAVAM', 'Chassi', 'Cor', 'Propriedade', 'Código do proprietário', 'Proprietário',
              'CPF/CNPJ do proprietário', 'ANTT', 'Código do motorista', 'Motorista', 'CPF do motorista', 'CNH', 'Gerenciamento de risco',
              'Validade do cadastro', 'Atualizado na Atua em', 'Situação na Atua', 'Código da cidade', 'Cidade', 'Código da UF', 'UF',
              'Mês de cadastro', 'Mês de atualização', 'WhatsApp do proprietário confirmado em', 'WhatsApp do motorista confirmado em',
              'Alto desempenho desde', 'Importado em', 'Removido da Atua em', 'Criado em', 'Atualizado em', 'Km no Atua',
              'Km atualizado em'
            ],
          )
          expect(downloaded_xlsx_records.pluck('Placa')).to eq(%w[BEV4G50 EXU0F72])
          expect(downloaded_xlsx_records.last.compact).to eq(
            'Código' => truck.code, 'Placa' => 'EXU0F72', 'Categoria' => 'Caminhão / Cavalo', 'Marca' => 'VOLVO', 'Modelo' => 'FH 540',
            'Ano de fabricação' => 2021, 'Ano do modelo' => 2022, 'Propriedade' => 'Próprio', 'Código do motorista' => 760,
            'Motorista' => 'JOSE DA SILVA', 'Situação na Atua' => 'Normal', 'Importado em' => DateTime.new(2026, 10, 1, 8, 30),
            'Criado em' => DateTime.new(2026, 10, 1, 8, 30), 'Atualizado em' => DateTime.new(2026, 10, 2, 17, 45),
            'Km no Atua' => 462_345, 'Km atualizado em' => DateTime.new(2026, 11, 2, 5, 30)
          )
        end

        scenario 'exports only the vehicles that match the filters and the sort' do
          visit vehicles_path(category: 'Carreta', sort: 'plate', direction: 'desc', page: 2)

          expect(page).to have_link('Exportar Excel', href: vehicles_path(category: 'Carreta', sort: 'plate', direction: 'desc', format: :xlsx))

          visit vehicles_path(sort: 'plate', direction: 'desc', format: :xlsx)

          expect(Atua::Vehicle.count).to eq(6)
          expect(downloaded_xlsx_records.pluck('Placa')).to eq(%w[EXU0F72 BEV4G50])

          visit vehicles_path(category: 'Carreta', format: :xlsx)

          expect(downloaded_xlsx_records.pluck('Placa')).to eq(%w[BEV4G50])
        end

        scenario 'goes back to the listing with a message when the export service fails' do
          ClimateControl.modify(XLSX_EXPORT_URL: 'http://127.0.0.1:9') do
            visit vehicles_path(category: 'Carreta')
            click_on 'Exportar Excel'
          end

          expect(page).to have_current_path(vehicles_path(category: 'Carreta'))
          expect(page).to have_text('Não foi possível gerar a planilha do Excel agora. Tente novamente em alguns minutos.')
        end
      end
    end

    context 'when the listing is opened on a phone', :js do
      let!(:truck) do
        create(:atua_vehicle, tenant:, plate: 'EXU0F72', category: 'Caminhão / Cavalo', odometer_km: 462_345,
                              odometer_updated_at: Time.zone.local(2026, 11, 2, 5, 30))
      end

      before { create(:atua_transport_document, tenant:, vehicle_code: truck.code, issued_at: Time.current) }

      scenario 'hides the odometer column and sorts by it from the sort menu' do
        visit vehicles_path
        use_mobile_screen

        expect(page).to have_no_css('th', text: 'KM NO ATUA')
        click_on 'Ordenar por'
        within('.dropdown-menu') { click_on 'Km no Atua' }

        expect(page).to have_current_path(vehicles_path(sort: 'odometer_km', direction: 'desc'))
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end

      scenario 'shows the odometer on the vehicle screen' do
        visit vehicle_path(truck)
        use_mobile_screen

        expect(dl_to_hash('#vehicle_data')).to eq(
          'CÓDIGO' => truck.code.to_s,
          'PLACA' => 'EXU0F72',
          'CATEGORIA' => 'Caminhão / Cavalo',
          'TIPO DO VEÍCULO' => '-',
          'MARCA' => '-',
          'MODELO' => '-',
          'ANO FABRICAÇÃO/MODELO' => '-',
          'COR' => '-',
          'CARROCERIA' => '-',
          'RODADO' => '-',
          'CHASSI' => '-',
          'RENAVAM' => '-',
          'ANTT' => '-',
          'CIDADE' => '-',
          'SITUAÇÃO NA ATUA' => 'Normal',
          'GERENCIAMENTO DE RISCO' => '-',
          'VALIDADE DO CADASTRO' => '-',
          'KM NO ATUA' => '462.345 km Atualizado em 02/11/2026',
        )
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    context 'when a vehicle has every detail' do
      let!(:drivers_resource) { create(:resource, name: 'Motoristas', slug: 'drivers', writable: false) }
      let!(:expenses_resource) { create(:resource, name: 'Despesas', slug: 'expenses', writable: false) }
      let!(:transport_documents_resource) { create(:resource, name: 'CT-es', slug: 'transport_documents', writable: false) }
      let!(:vehicle) do
        create(:atua_vehicle, tenant:, code: 812, plate: 'EXU0F72', category: 'Caminhão / Cavalo', vehicle_kind: 'TRUCK', brand: 'VOLVO',
                              model: 'FH 540', manufacture_year: 2021, model_year: 2022, color: 'BRANCA', body: 'NAO APLICAVEL',
                              wheelset: 'TRUCK', chassis: '9BVRG40D5ME123456', renavam: '01234567890', antt: '012345678',
                              city: 'IPATINGA', state: 'MG', status: 'Normal', risk_status: 'Liberado',
                              data_expires_on: Date.new(2027, 3, 31), ownership: 'Agregado', owner_name: 'JR TRANSPORTES LTDA',
                              owner_document: '12.345.678/0001-90', driver_code: 760, driver_name: 'JOSE DA SILVA',
                              driver_document: '808.542.250-64', driver_license: '604269044', odometer_km: 1_250_000,
                              odometer_updated_at: Time.zone.local(2026, 12, 3, 5, 30))
      end
      let!(:trip) { create(:atua_transport_document, tenant:, vehicle_code: vehicle.code, issued_at: Time.current) }

      scenario 'shows every detail of the vehicle' do
        visit vehicles_path
        click_on 'EXU0F72'

        expect(page).to have_current_path(vehicle_path(vehicle), ignore_query: true)
        expect(page).to have_css('h1.page-title', text: 'Veículo EXU0F72')
        expect(dl_to_hash('#vehicle_data')).to eq(
          'Código' => '812',
          'Placa' => 'EXU0F72',
          'Categoria' => 'Caminhão / Cavalo',
          'Tipo do veículo' => 'TRUCK',
          'Marca' => 'VOLVO',
          'Modelo' => 'FH 540',
          'Ano fabricação/modelo' => '2021/2022',
          'Cor' => 'BRANCA',
          'Carroceria' => 'NAO APLICAVEL',
          'Rodado' => 'TRUCK',
          'Chassi' => '9BVRG40D5ME123456',
          'RENAVAM' => '01234567890',
          'ANTT' => '012345678',
          'Cidade' => 'IPATINGA/MG',
          'Situação na Atua' => 'Normal',
          'Gerenciamento de risco' => 'Liberado',
          'Validade do cadastro' => '31/03/2027',
          'Km no Atua' => '1.250.000 km Atualizado em 03/12/2026',
        )
        expect(dl_to_hash('#ownership_data')).to eq(
          'Propriedade' => 'Agregado',
          'Proprietário' => 'JR TRANSPORTES LTDA 12.345.678/0001-90',
          'Motorista' => 'JOSE DA SILVA',
          'CPF do motorista' => '808.542.250-64',
          'CNH' => '604269044',
        )
      end

      scenario 'opens the driver of the vehicle' do
        visit vehicle_path(vehicle)
        click_on 'JOSE DA SILVA'

        expect(page).to have_current_path(driver_path(760))
      end

      scenario 'goes back to the filtered listing it came from' do
        visit vehicles_path(plate: 'exu0f72', sort: 'plate', direction: 'desc')
        click_on 'EXU0F72'
        find('.btn-back').click

        expect(page).to have_current_path(vehicles_path(plate: 'exu0f72', sort: 'plate', direction: 'desc'))
      end

      scenario 'goes back to the driver it came from' do
        visit vehicle_path(vehicle)
        click_on 'JOSE DA SILVA'
        click_on 'EXU0F72'
        find('.btn-back').click

        expect(page).to have_current_path(driver_path(760))
      end

      scenario 'goes back to the screen of a link that does not carry the origin' do
        page.driver.header('Referer', "#{Capybara.app_host}#{driver_path(760)}")
        visit vehicle_path(vehicle)

        expect(page).to have_current_path(vehicle_path(vehicle, return_to: driver_path(760)))

        find('.btn-back').click

        expect(page).to have_current_path(driver_path(760))
      end

      scenario 'goes back to the listing when opened directly' do
        visit vehicle_path(vehicle)

        expect(page).to have_link(href: vehicles_path, class: 'btn-back')
      end

      scenario 'ignores an origin outside the app' do
        visit vehicle_path(vehicle, return_to: '//evil.example.com/vehicles')

        expect(page).to have_link(href: vehicles_path, class: 'btn-back')
      end

      scenario 'tells that the plate has no empty legs' do
        visit vehicle_path(vehicle)

        expect(EmptyLeg.count).to eq(0)
        expect(page).to have_text('Nenhum trecho rodado vazio por esta placa.')
      end

      context 'when the plate has empty legs' do
        let!(:betim) do
          create(:location, lookup_key: 'RUA DAS FLORES 10|BETIM|MG', street: 'RUA DAS FLORES 10', city: 'BETIM', state: 'MG',
                            precision_type: 'address')
        end
        let!(:ipatinga) { create(:location, lookup_key: '|IPATINGA|MG', city: 'IPATINGA', state: 'MG') }
        let!(:contagem) { create(:location, lookup_key: '|CONTAGEM|MG', city: 'CONTAGEM', state: 'MG') }

        before do
          create(:atua_manifest, tenant:, code: 41_200, plate: 'EXU0F72', trip_started_at: Time.zone.local(2026, 10, 3, 8))
          create(:atua_manifest, tenant:, code: 41_300, plate: 'EXU0F72', trip_started_at: nil, departure_on: Date.new(2026, 10, 7))
          create(:atua_manifest, tenant:, code: 41_400, plate: 'EXU0F72', trip_started_at: Time.zone.local(2026, 10, 9, 6))
          create(:empty_leg, tenant:, plate: 'EXU0F72', next_manifest_code: 41_200, origin: betim, destination: ipatinga,
                             distance_km: BigDecimal('217.44'), precision_type: 'city')
          create(:empty_leg, tenant:, plate: 'EXU0F72', next_manifest_code: 41_400, origin: ipatinga, destination: contagem,
                             distance_km: BigDecimal('48.2'), precision_type: 'city')
          create(:empty_leg, tenant:, plate: 'EXU0F72', next_manifest_code: 41_300, origin: contagem, destination: nil,
                             status_type: 'unlocated', distance_km: nil, precision_type: nil)
          create(:atua_manifest, tenant:, code: 41_500, plate: 'QWE1A23', trip_started_at: Time.zone.local(2026, 10, 4))
          create(:empty_leg, tenant:, plate: 'QWE1A23', next_manifest_code: 41_500)
          create(:atua_manifest, tenant: other_tenant, code: 41_600, plate: 'EXU0F72', trip_started_at: Time.zone.local(2026, 10, 5))
          create(:empty_leg, tenant: other_tenant, plate: 'EXU0F72', next_manifest_code: 41_600)
        end

        scenario 'lists every empty leg of the plate from the latest trip with the total' do
          visit vehicle_path(vehicle)

          expect(EmptyLeg.where(tenant:, plate: 'EXU0F72').count).to eq(3)
          expect(html_table_to_rows(table: find_by_id('vehicle_empty_legs'))).to eq(
            [
              ['Dt. Viagem', 'Saída (última entrega)', 'Chegada (coleta)', 'Precisão', 'KM vazio'],
              ['09/10/2026', 'IPATINGA/MG', 'CONTAGEM/MG', 'Centro da cidade', '48,20 km'],
              ['07/10/2026', 'CONTAGEM/MG', '-', '-', 'Endereço não localizado'],
              ['03/10/2026', 'RUA DAS FLORES 10 - BETIM/MG', 'IPATINGA/MG', 'Centro da cidade', '217,44 km'],
            ],
          )
          expect(page).to have_css('#vehicle_empty_legs_total', text: 'Total de KM vazio 265,64 km')
        end
      end

      context 'when the plate has a maintenance order without the maintenance module' do
        let!(:maintenance_order) { create(:maintenance_order, tenant:, plate: 'EXU0F72') }

        scenario 'does not show the maintenance orders' do
          visit vehicle_path(vehicle)

          expect(MaintenanceOrder.count).to eq(1)
          expect(page).to have_no_text('Ordens de serviço')
          expect(page).to have_no_table('vehicle_maintenance_orders')
        end
      end

      context 'with the maintenance module', flipper: :maintenance do
        scenario 'tells that the vehicle has no maintenance orders' do
          visit vehicle_path(vehicle)

          expect(MaintenanceOrder.count).to eq(0)
          expect(page).to have_text('Ordens de serviço')
          expect(page).to have_text('Nenhuma ordem de serviço para este veículo.')
        end

        context 'when the plate has maintenance orders' do
          let!(:brakes) do
            create(:maintenance_order, tenant:, number: 1201, plate: 'EXU0F72', opened_at: Time.zone.local(2026, 10, 3, 8, 15),
                                       maintenance_type: 'corrective', reported_defect: 'Freio puxando para a direita',
                                       performed_service: 'Troca das pastilhas', status_type: 'finished',
                                       finished_at: Time.zone.local(2026, 10, 4, 17, 40))
          end
          let!(:oil) do
            create(:maintenance_order, tenant:, number: 1250, plate: 'EXU0F72', opened_at: Time.zone.local(2026, 11, 20, 7),
                                       maintenance_type: 'preventive', reported_defect: 'Troca de óleo', status_type: 'in_progress')
          end

          before do
            create(:maintenance_order, tenant:, number: 1300, plate: 'BEV4G50', reported_defect: 'Pneu da carreta')
            create(:maintenance_order, tenant: other_tenant, number: 1201, plate: 'EXU0F72', reported_defect: 'Outra empresa')
          end

          scenario 'lists the maintenance orders of the plate with their status' do
            visit vehicle_path(vehicle)

            expect(MaintenanceOrder.count).to eq(4)
            expect(html_table_to_rows(table: find_by_id('vehicle_maintenance_orders'))).to eq(
              [
                ['Nº da OS', 'Abertura', 'Tipo de manutenção', 'Defeito relatado', 'Serviço executado', 'Conclusão', 'Situação'],
                ['1250', '20/11/2026 07:00', 'Preventiva', 'Troca de óleo', '-', '-', 'Em execução'],
                ['1201', '03/10/2026 08:15', 'Corretiva', 'Freio puxando para a direita', 'Troca das pastilhas', '04/10/2026 17:40', 'Concluída'],
              ],
            )
          end

          scenario 'does not link the maintenance order on the logistics subdomain' do
            visit vehicle_path(vehicle)

            expect(page).to have_css('#vehicle_maintenance_orders', text: '1250')
            expect(page).to have_no_link('1250')
          end

          context 'on the app subdomain', :app do
            let!(:maintenance_orders_resource) { create(:resource, slug: 'maintenance_orders') }

            scenario 'links the maintenance order to its screen' do
              visit vehicle_path(vehicle)

              click_on '1250'

              expect(page).to have_current_path(maintenance_order_path(oil))
            end
          end

          context 'when they fill more than one page' do
            let!(:newer_orders) { create_list(:maintenance_order, 10, tenant:, plate: 'EXU0F72', opened_at: Time.zone.local(2026, 11, 25, 9)) }

            scenario 'paginates the maintenance orders without moving the other tables' do
              visit vehicle_path(vehicle)

              expect(MaintenanceOrder.count).to eq(14)
              expect(html_table_to_rows(table: find_by_id('vehicle_maintenance_orders')).size).to eq(11)

              click_on 'Próxima'

              expect(page).to have_current_path(/maintenance_orders_page=2/)
              expect(html_table_to_rows(table: find_by_id('vehicle_maintenance_orders')).drop(1).map(&:first)).to eq(%w[1250 1201])
            end
          end
        end
      end

      scenario 'tells that the vehicle has no expenses' do
        visit vehicle_path(vehicle)

        expect(Atua::Expense.count).to eq(0)
        expect(page).to have_text('Nenhuma despesa vinculada a este veículo ou aos fretes dele.')
      end

      context 'when the vehicle and its freights have expenses' do
        let!(:transport_document) { create(:atua_transport_document, tenant:, number: '74512', vehicle_code: 812, plate: 'EXU0F72') }
        let!(:tire) do
          create(:atua_expense, tenant:, code: 590_301, posted_at: Time.zone.local(2026, 10, 5, 10), posted_on: Date.new(2026, 10, 5),
                                history_name: 'PNEUS', payee_name: 'PNEUS BH LTDA', plate: 'EXU0F72', total_cents: 200_000,
                                cost_object: vehicle)
        end
        let!(:toll) do
          create(:atua_expense, tenant:, code: 590_302, posted_at: Time.zone.local(2026, 10, 2, 7), posted_on: Date.new(2026, 10, 2),
                                history_name: 'PEDAGIO', payee_name: 'VIA 040', plate: 'EXU0F72', total_cents: 15_000,
                                cost_object: transport_document)
        end

        before do
          other_truck = create(:atua_vehicle, tenant:, code: 900, plate: 'UAV4A05')
          create(:atua_expense, tenant:, history_name: 'OUTRO CAMINHAO', plate: 'UAV4A05', cost_object: other_truck)
          create(:atua_expense, tenant:, history_name: 'REMOVIDA', plate: 'EXU0F72', cost_object: vehicle,
                                removed_from_atua_at: Time.current)
          create(:atua_expense, tenant:, history_name: 'ALUGUEL', plate: nil)
          stranger_truck = create(:atua_vehicle, tenant: other_tenant, code: 812, plate: 'EXU0F72')
          create(:atua_expense, tenant: other_tenant, history_name: 'ESTRANHA', plate: 'EXU0F72', cost_object: stranger_truck)
        end

        scenario 'lists its own expenses and the expenses of its freights with the totals' do
          visit vehicle_path(vehicle)

          expect(Atua::Expense.count).to eq(6)
          expect(html_table_to_rows(table: find_by_id('vehicle_expenses'))).to eq(
            [
              ['Histórico', 'Lançado em', 'Origem', 'Favorecido', 'Valor total'],
              ['PNEUS', '05/10/2026', 'Veículo', 'PNEUS BH LTDA', 'R$ 2.000,00'],
              ['PEDAGIO', '02/10/2026', 'CT-e 74512', 'VIA 040', 'R$ 150,00'],
            ],
          )
          expect(dl_to_hash('#vehicle_expenses_totals')).to eq(
            'Despesas diretas do veículo' => 'R$ 2.000,00',
            'Despesas dos fretes' => 'R$ 150,00',
            'Total de despesas' => 'R$ 2.150,00',
          )
        end

        scenario 'opens the expense and the freight of the expense' do
          visit vehicle_path(vehicle)

          expect(page).to have_link('CT-e 74512', href: transport_document_path(transport_document, return_to: vehicle_path(vehicle)))

          click_on 'PNEUS'

          expect(page).to have_current_path(expense_path(tire))
        end
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }
    let!(:vehicle) { create(:atua_vehicle, tenant:, plate: 'EXU0F72', driver_code: 760, driver_name: 'JOSE DA SILVA') }
    let!(:trip) { create(:atua_transport_document, tenant:, vehicle_code: vehicle.code, issued_at: Time.current) }

    before { login_as(operator, scope: :user) }

    context 'without access to the vehicles' do
      scenario 'is sent back with an access denied message' do
        visit vehicles_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end

      scenario 'cannot open a vehicle' do
        visit vehicle_path(vehicle)

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the vehicles' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'lists and opens the vehicles' do
        visit vehicles_path

        expect(Atua::Vehicle.count).to eq(1)
        expect(html_table_to_rows.size).to eq(2)

        click_on 'EXU0F72'

        expect(page).to have_current_path(vehicle_path(vehicle, return_to: vehicles_path))
      end

      scenario 'does not link the driver without access to the drivers' do
        visit vehicle_path(vehicle)

        expect(page).to have_css('#ownership_data', text: 'JOSE DA SILVA')
        expect(page).to have_no_link('JOSE DA SILVA')
      end

      context 'when the vehicle has expenses' do
        let!(:tire) { create(:atua_expense, tenant:, history_name: 'PNEUS', plate: 'EXU0F72', cost_object: vehicle) }

        scenario 'does not show the expenses without access to them' do
          visit vehicle_path(vehicle)

          expect(Atua::Expense.count).to eq(1)
          expect(page).to have_no_text('Despesas do veículo')
          expect(page).to have_no_text('PNEUS')
        end
      end

      context 'when the plate has maintenance orders', flipper: :maintenance do
        let!(:maintenance_order) { create(:maintenance_order, tenant:, number: 1201, plate: 'EXU0F72', reported_defect: 'Freio puxando') }

        scenario 'shows the maintenance orders without access to them' do
          visit vehicle_path(vehicle)

          expect(MaintenanceOrder.count).to eq(1)
          expect(page).to have_css('#vehicle_maintenance_orders', text: 'Freio puxando')
          expect(page).to have_no_link('1201')
        end
      end
    end
  end

  context 'on the maintenance module', :maintenance, flipper: :maintenance do
    let!(:maintenance_orders_resource) { create(:resource, name: 'Ordens de serviço', slug: 'maintenance_orders') }
    let!(:maintenance_resource) { create(:resource, name: 'Módulo de manutenção', slug: 'maintenance', writable: false) }
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:vehicle) { create(:atua_vehicle, tenant:, plate: 'EXU0F72') }
    let!(:trip) { create(:atua_transport_document, tenant:, vehicle_code: vehicle.code, issued_at: Time.current) }
    let!(:maintenance_order) { create(:maintenance_order, tenant:, number: 1201, plate: 'EXU0F72') }

    before { login_as(owner, scope: :user) }

    scenario 'opens the maintenance order of the vehicle' do
      visit vehicle_path(vehicle)

      click_on '1201'

      expect(page).to have_current_path(maintenance_order_path(maintenance_order))
    end
  end

  context 'on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:vehicle) { create(:atua_vehicle, tenant:, plate: 'EXU0F72') }
    let!(:trip) { create(:atua_transport_document, tenant:, vehicle_code: vehicle.code, issued_at: Time.current) }

    before do
      login_as(owner, scope: :user)
      use_mobile_screen
    end

    scenario 'keeps only the essential columns without horizontal scroll' do
      visit vehicles_path

      expect(page).to have_link('EXU0F72')
      expect(page).to have_no_css('th', text: 'Categoria')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    context 'with the Excel export enabled' do
      scenario 'shows both export buttons as icons without horizontal scroll on a narrow phone' do
        use_mobile_screen(width: 360, height: 780)
        visit vehicles_path

        expect(page).to have_link('EXU0F72')
        expect(page).to have_link(title: 'Exportar PDF')
        expect(page).to have_link(title: 'Exportar Excel', href: vehicles_path(format: :xlsx))
        expect(page).to have_no_text('Exportar Excel')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    context 'when the plate has empty legs' do
      let!(:location) do
        create(:location, lookup_key: 'AVENIDA DAS INDUSTRIAS 1500|SANTANA DE PARNAIBA|SP', street: 'AVENIDA DAS INDUSTRIAS 1500',
                          city: 'SANTANA DE PARNAIBA', state: 'SP')
      end

      before do
        create(:atua_manifest, tenant:, code: 41_200, plate: 'EXU0F72', trip_started_at: Time.zone.local(2026, 10, 3, 8))
        create(:empty_leg, tenant:, plate: 'EXU0F72', next_manifest_code: 41_200, origin: location, destination: location)
      end

      scenario 'keeps only the trip date and the distance without horizontal scroll' do
        visit vehicle_path(vehicle)

        expect(page).to have_css('#vehicle_empty_legs td', text: '48,20 km')
        expect(page).to have_no_css('#vehicle_empty_legs th', text: 'Saída (última entrega)')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    context 'when the vehicle has expenses' do
      let!(:expenses_resource) { create(:resource, name: 'Despesas', slug: 'expenses', writable: false) }

      before { create(:atua_expense, tenant:, history_name: 'PNEUS', plate: 'EXU0F72', total_cents: 200_000, cost_object: vehicle) }

      scenario 'keeps only the history and the total of the expenses without horizontal scroll' do
        visit vehicle_path(vehicle)

        expect(page).to have_css('#vehicle_expenses td', text: 'R$ 2.000,00')
        expect(page).to have_no_css('#vehicle_expenses th', text: 'Origem')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    context 'when the plate has maintenance orders', flipper: :maintenance do
      before do
        create(:maintenance_order, tenant:, number: 1201, plate: 'EXU0F72', reported_defect: 'Freio puxando', status_type: 'finished',
                                   finished_at: Time.zone.local(2026, 11, 12, 17))
      end

      scenario 'keeps only the number, the opening and the status without horizontal scroll' do
        visit vehicle_path(vehicle)

        expect(page).to have_css('#vehicle_maintenance_orders td', text: 'Concluída')
        expect(page).to have_no_css('#vehicle_maintenance_orders th', text: 'Defeito relatado', visible: :visible)
        expect(page).to have_no_text('Freio puxando')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end
  end
end
