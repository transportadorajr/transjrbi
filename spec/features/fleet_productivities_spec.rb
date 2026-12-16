require 'rails_helper'

describe 'Fleet productivity' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Produtividade de frota', slug: 'fleet_productivity', writable: false) }
  let(:october) { { start_date: '2026-10-01', end_date: '2026-10-31' } }

  context 'without a signed in user' do
    scenario 'redirects to the login screen' do
      visit fleet_productivity_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }

    before { login_as(operator, scope: :user) }

    context 'without access to the fleet productivity' do
      scenario 'is sent back with an access denied message' do
        visit fleet_productivity_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the fleet productivity' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'opens the screen from the intelligence menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Inteligência'
          click_on 'Produtividade de frota'
        end

        expect(page).to have_current_path(fleet_productivity_path)
        expect(page).to have_css('h1', exact_text: 'Produtividade de frota')
        expect(page).to have_text('Nenhum registro encontrado', count: 2)
      end
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no empty legs' do
      scenario 'shows the empty state of an analytic screen on both tables and no chart' do
        travel_to(Date.new(2026, 10, 19)) { visit fleet_productivity_path }

        expect(EmptyLeg.count).to eq(0)
        expect(page).to have_text('Viagens iniciadas de 18/10/2026 a 24/10/2026')
        expect(page).to have_text('Nenhum registro encontrado', count: 2)
        expect(page).to have_text('Tente ajustar ou limpar os filtros. Se esperava dados aqui, confira a última sincronização com a Atua.', count: 2)
        expect(page).to have_no_text('crie um novo registro')
        expect(page).to have_no_css('#fleet_productivity_routes_chart')
        expect(page).to have_no_table
      end
    end

    context 'when a truck carried a CE without an MDF-e between two trips' do
      let(:november) { { start_date: '2026-11-01', end_date: '2026-11-30' } }
      let!(:cuiaba) { create(:location, lookup_key: '|CUIABA|MT', city: 'CUIABA', state: 'MT') }
      let!(:campo_verde) { create(:location, lookup_key: '|CAMPO VERDE|MT', city: 'CAMPO VERDE', state: 'MT') }
      let!(:guaruja) { create(:location, lookup_key: '|GUARUJA|SP', city: 'GUARUJA', state: 'SP') }
      let!(:santa_gertrudes) { create(:location, lookup_key: '|SANTA GERTRUDES|SP', city: 'SANTA GERTRUDES', state: 'SP') }

      before do
        create(:atua_manifest, tenant:, code: 41_660, plate: 'BEJ4G50', trip_started_at: Time.zone.local(2026, 11, 18, 10))
        create(:atua_manifest, tenant:, code: 41_883, plate: 'BEJ4G50', trip_started_at: Time.zone.local(2026, 11, 29, 8))
        create(:atua_transport_document, tenant:, code: 94_633, document_kind: 'ce', plate: 'BEJ4G50', issued_at: Time.zone.local(2026, 11, 25, 11, 28))
        create(:empty_leg, tenant:, plate: 'BEJ4G50', previous_manifest_code: 41_660, next_manifest_code: nil, next_transport_document_code: 94_633,
                           origin: cuiaba, destination: campo_verde, distance_km: BigDecimal('131.2'))
        create(:empty_leg, tenant:, plate: 'BEJ4G50', previous_manifest_code: nil, previous_transport_document_code: 94_633, next_manifest_code: 41_883,
                           origin: guaruja, destination: santa_gertrudes, distance_km: BigDecimal('246.8'))
      end

      scenario 'ranks the empty runs before and after the CE instead of one run across it' do
        visit fleet_productivity_path(november)

        expect(EmptyLeg.count).to eq(2)
        expect(first('.counter-card').text.squish).to eq('Trechos vazios 2')
        expect(html_table_to_rows(table: find('#fleet_productivity_routes table'))).to eq(
          [
            ['Trecho', 'Trechos', 'KM médio', 'KM vazio'],
            ['GUARUJA/SP → SANTA GERTRUDES/SP', '1', '247 km', '247 km'],
            ['CUIABA/MT → CAMPO VERDE/MT', '1', '131 km', '131 km'],
          ],
        )
        expect(page).to have_no_text('CUIABA/MT → SANTA GERTRUDES/SP')
      end
    end

    context 'when the trucks ran empty between located places' do
      let!(:vale_do_aco) { create(:macro_region, tenant:) }
      let!(:coamo) { create(:customer_group, tenant:, name: 'COAMO') }
      let!(:ipatinga) { create(:location, lookup_key: '|IPATINGA|MG', city: 'IPATINGA', state: 'MG') }
      let!(:belo_horizonte) { create(:location, lookup_key: '|BELO HORIZONTE|MG', city: 'BELO HORIZONTE', state: 'MG') }
      let!(:coamo_leg) do
        create(:empty_leg, tenant:, plate: 'RVR8J90', next_manifest_code: 41_002, origin: ipatinga, destination: belo_horizonte,
                           distance_km: BigDecimal('150'))
      end

      before do
        create(:atua_manifest, tenant:, code: 41_001, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 10, 2, 8))
        create(:atua_manifest, tenant:, code: 41_002, plate: 'RVR8J90', trip_started_at: Time.zone.local(2026, 10, 10, 7))
        create(:atua_manifest, tenant:, code: 41_003, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 10, 20, 6))
        create(:atua_manifest, tenant:, code: 41_004, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 9, 20, 6))
        create(:atua_manifest, tenant:, code: 41_005, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 10, 25, 6))
        create(:atua_manifest, tenant: other_tenant, code: 41_001, plate: 'OUT1A11', trip_started_at: Time.zone.local(2026, 10, 2, 8))
        create(:empty_leg, tenant:, plate: 'RVR2C34', next_manifest_code: 41_001, origin: belo_horizonte, destination: ipatinga, distance_km: 80)
        create(:empty_leg, tenant:, plate: 'RVR2C34', next_manifest_code: 41_003, origin: ipatinga, destination: belo_horizonte, distance_km: 160)
        create(:empty_leg, tenant:, plate: 'RVR2C34', next_manifest_code: 41_004, origin: ipatinga, destination: belo_horizonte, distance_km: 999)
        create(:empty_leg, tenant:, plate: 'RVR2C34', next_manifest_code: 41_005, status_type: 'unrouted', origin: ipatinga, destination: belo_horizonte,
                           distance_km: nil)
        create(:empty_leg, tenant: other_tenant, plate: 'OUT1A11', next_manifest_code: 41_001, origin: ipatinga, destination: belo_horizonte,
                           distance_km: 777)
        create(:atua_customer, tenant:, code: 7501, customer_group: coamo)
        create(:atua_transport_document, tenant:, code: 90_001, taker_code: 7501)
        create(:empty_leg_transport_document, empty_leg: coamo_leg, transport_document_code: 90_001)
      end

      scenario 'ranks the routes and the unloading regions the trucks ran empty in the period' do
        visit fleet_productivity_path(october)

        expect(EmptyLeg.count).to eq(6)
        expect(page).to have_text('Viagens iniciadas de 01/10/2026 a 31/10/2026')
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(
          ['Trechos vazios 3', 'KM vazio 390 km', 'KM vazio médio 130 km', 'Trechos não medidos 1'],
        )
        within('#fleet_productivity_routes_chart') do
          expect(page).to have_css('.chart-card-title', text: 'KM vazio por trecho')
        end
        expect(html_table_to_rows(table: find('#fleet_productivity_routes table'))).to eq(
          [
            ['Trecho', 'Trechos', 'KM médio', 'KM vazio'],
            ['IPATINGA/MG → BELO HORIZONTE/MG', '2', '155 km', '310 km'],
            ['BELO HORIZONTE/MG → IPATINGA/MG', '1', '80 km', '80 km'],
          ],
        )
        expect(html_table_to_rows(table: find('#fleet_productivity_regions table'))).to eq(
          [
            ['Região da descarga', 'Trechos', 'KM médio', 'KM vazio'],
            ['VALE DO AÇO/MG', '2', '155 km', '310 km'],
            ['Sem macro região', '1', '80 km', '80 km'],
          ],
        )
        expect(page).to have_no_text('999 km')
        expect(page).to have_no_text('777 km')
      end

      context 'when clicking on a bar of the empty km chart', :js do
        def click_route(label, above: 0)
          expect(page).to have_css('#fleet_productivity_routes_chart [data-controller="ranking-chart"] canvas')

          page.execute_script(<<~JS, label, above)
            const [label, above] = arguments;
            const chart = Object.values(Chartkick.charts)[0].getChartObject();
            const rect = chart.canvas.getBoundingClientRect();
            const y = chart.scales.y.getPixelForValue(chart.data.labels.indexOf(label));
            chart.canvas.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: rect.left + chart.chartArea.left + 10, clientY: rect.top + y - above }));
          JS
        end

        before do
          create(:atua_manifest, tenant:, code: 40_002, number: 30_002, plate: 'RVR8J90', trip_started_at: Time.zone.local(2026, 10, 8, 7))
          create(:atua_manifest, tenant:, code: 40_003, number: 30_003, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 10, 18, 7))
          Atua::Manifest.where(tenant:, code: [41_002, 41_003]).find_each { |manifest| manifest.update!(number: manifest.code - 10_000) }
          coamo_leg.update!(previous_manifest_code: 40_002)
          EmptyLeg.find_by!(tenant:, next_manifest_code: 41_003).update!(previous_manifest_code: 40_003)
        end

        scenario 'lists the empty trips of the route from the longest to the shortest' do
          visit fleet_productivity_path(october)
          click_route('IPATINGA/MG → BELO HORIZONTE/MG')

          expect(page).to have_css('#fleet_productivity_route_legs_modal.show .modal-title', text: 'IPATINGA/MG → BELO HORIZONTE/MG')
          within('#fleet_productivity_route_legs_modal') do
            expect(page).to have_text('Viagens iniciadas de 01/10/2026 a 31/10/2026')
            expect(html_table_to_rows).to eq(
              [
                ['PLACA', 'SAÍDA (ÚLTIMA ENTREGA)', 'CHEGADA (COLETA)', 'KM VAZIO'],
                ['RVR2C34 20/10/2026', 'IPATINGA/MG 30003', 'BELO HORIZONTE/MG 31003', '160 km'],
                ['RVR8J90 10/10/2026', 'IPATINGA/MG 30002', 'BELO HORIZONTE/MG 31002', '150 km'],
                ['2 viagens vazias', '', '', '310 km'],
              ],
            )
            expect(page).to have_no_text('999 km')
            expect(page).to have_no_text('777 km')
          end
          expect(EmptyLeg.where(tenant:).count).to eq(5)
          expect(page).to have_current_path(fleet_productivity_path(october))
        end

        context 'with access to the MDF-es' do
          let!(:manifest) { Atua::Manifest.find_by!(tenant:, code: 40_003) }

          before { create(:resource, name: 'Manifestos', slug: 'manifests', writable: false) }

          scenario 'opens the MDF-e of a trip of the route out of the modal' do
            visit fleet_productivity_path(october)
            click_route('IPATINGA/MG → BELO HORIZONTE/MG')

            expect(page).to have_css('#fleet_productivity_route_legs_modal.show td', text: 'RVR2C34')
            within_modal('#fleet_productivity_route_legs_modal') { click_on '30003' }

            expect(page).to have_current_path(manifest_path(manifest), ignore_query: true)
            expect(page).to have_no_text('Content missing')
          end
        end

        scenario 'keeps the filters of the screen in the trips of the route' do
          visit fleet_productivity_path(october.merge(plate: 'RVR8J90'))
          click_route('IPATINGA/MG → BELO HORIZONTE/MG')

          within('#fleet_productivity_route_legs_modal') do
            expect(html_table_to_rows.drop(1)).to eq(
              [['RVR8J90 10/10/2026', 'IPATINGA/MG 30002', 'BELO HORIZONTE/MG 31002', '150 km'], ['1 viagem vazia', '', '', '150 km']],
            )
          end
          expect(EmptyLeg.where(tenant:).count).to eq(5)
        end

        context 'when the route has more trips than fit on a page' do
          before do
            25.times do |index|
              create(:atua_manifest, tenant:, code: 60_000 + index, plate: 'RVR9A00', trip_started_at: Time.zone.local(2026, 10, 22, 6) + index.minutes)
              create(:empty_leg, tenant:, plate: 'RVR9A00', next_manifest_code: 60_000 + index, origin: ipatinga, destination: belo_horizonte,
                                 distance_km: 100 + index)
            end
          end

          scenario 'pages the trips inside the modal keeping the totals of the route' do
            visit fleet_productivity_path(october)
            click_route('IPATINGA/MG → BELO HORIZONTE/MG')
            within('#fleet_productivity_route_legs_modal .table-pagination') { click_on '2' }

            within('#fleet_productivity_route_legs_modal') do
              expect(page).to have_css('td', text: '116 km')
              rows = html_table_to_rows.drop(1)
              expect(rows[0..-2].map(&:last)).to eq((107..116).reverse_each.map { |distance| "#{distance} km" })
              expect(rows.last).to eq(['27 viagens vazias', '', '', '3.110 km'])
            end
            expect(EmptyLeg.where(tenant:).count).to eq(30)
            expect(page).to have_current_path(fleet_productivity_path(october))
          end
        end

        context 'when the name of the route is above its bar on a phone screen' do
          before do
            create(:atua_manifest, tenant:, code: 40_001, number: 30_001, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 9, 30, 8))
            Atua::Manifest.find_by!(tenant:, code: 41_001).update!(number: 31_001)
            EmptyLeg.find_by!(tenant:, next_manifest_code: 41_001).update!(previous_manifest_code: 40_001)
          end

          scenario 'opens the trips of the route when its name is touched' do
            use_mobile_screen(width: 360)
            visit fleet_productivity_path(october)
            click_route('BELO HORIZONTE/MG → IPATINGA/MG', above: 20)

            expect(page).to have_css('#fleet_productivity_route_legs_modal.show .modal-title', text: 'BELO HORIZONTE/MG → IPATINGA/MG')
            within('#fleet_productivity_route_legs_modal') do
              expect(html_table_to_rows).to eq(
                [
                  ['PLACA', 'SAÍDA (ÚLTIMA ENTREGA)', 'CHEGADA (COLETA)', 'KM VAZIO'],
                  ['RVR2C34 02/10/2026', 'BELO HORIZONTE/MG 30001', 'IPATINGA/MG 31001', '80 km'],
                  ['1 viagem vazia', '', '', '80 km'],
                ],
              )
            end
            expect(EmptyLeg.where(tenant:).count).to eq(5)
          end
        end

        scenario 'fits the trips of the route on a phone screen' do
          use_mobile_screen(width: 360)
          visit fleet_productivity_path(october)
          click_route('IPATINGA/MG → BELO HORIZONTE/MG')

          expect(page).to have_css('#fleet_productivity_route_legs_modal.show td', text: 'RVR2C34')
          expect(EmptyLeg.where(tenant:).count).to eq(5)
          expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
        end
      end

      scenario 'sends back to the screen when the route of the trips no longer exists' do
        visit legs_fleet_productivity_path(october.merge(key: 'CASCAVEL|PR|IPATINGA|MG'))

        expect(page).to have_current_path(fleet_productivity_path(october))
        expect(page).to have_text('Este trecho não está mais disponível. Confira os dados atualizados.')
      end

      scenario 'filters the empty legs by the plate' do
        visit fleet_productivity_path(october.merge(plate: 'rvr8j90'))

        expect(EmptyLeg.count).to eq(6)
        expect(html_table_to_rows(table: find('#fleet_productivity_routes table')).drop(1))
          .to eq([['IPATINGA/MG → BELO HORIZONTE/MG', '1', '150 km', '150 km']])
      end

      scenario 'filters the empty legs by the customer group of the next load' do
        visit fleet_productivity_path(october)
        within('#filtersModal') do
          select 'COAMO', from: 'Grupo de clientes da próxima carga'
          click_on 'Aplicar Filtros'
        end

        expect(EmptyLeg.count).to eq(6)
        expect(first('.counter-card').text.squish).to eq('Trechos vazios 1')
        expect(html_table_to_rows(table: find('#fleet_productivity_routes table')).drop(1))
          .to eq([['IPATINGA/MG → BELO HORIZONTE/MG', '1', '150 km', '150 km']])
      end

      scenario 'rejects a period that ends before it starts' do
        visit fleet_productivity_path(start_date: '2026-10-31', end_date: '2026-10-01')

        expect(page).to have_current_path(fleet_productivity_path)
        expect(page).to have_text('Viagens até não pode ser anterior à data inicial')
      end

      scenario 'exports the empty routes and the unloading regions to their own sheets', :xlsx_service do
        visit fleet_productivity_path(october.merge(format: :xlsx))

        expect(EmptyLeg.count).to eq(6)
        expect(downloaded_xlsx_sheet_names).to eq(['Trechos rodados vazios', 'Regiões da descarga'])
        expect(downloaded_xlsx_records(0)).to eq(
          [{ 'Trecho' => 'IPATINGA/MG → BELO HORIZONTE/MG', 'Trechos' => 2, 'KM médio' => 155, 'KM vazio' => 310 },
           { 'Trecho' => 'BELO HORIZONTE/MG → IPATINGA/MG', 'Trechos' => 1, 'KM médio' => 80, 'KM vazio' => 80 }],
        )
        expect(downloaded_xlsx_records(1)).to eq(
          [{ 'Região da descarga' => 'VALE DO AÇO/MG', 'Trechos' => 2, 'KM médio' => 155, 'KM vazio' => 310 },
           { 'Região da descarga' => 'Sem macro região', 'Trechos' => 1, 'KM médio' => 80, 'KM vazio' => 80 }],
        )
      end

      context 'when the names of the routes are longer than half of a phone screen', :js do
        let!(:santa_isabel) { create(:location, lookup_key: '|SANTA ISABEL DO IVAI|PR', city: 'SANTA ISABEL DO IVAI', state: 'PR') }
        let!(:sao_jose) { create(:location, lookup_key: '|SAO JOSE DOS CAMPOS|SP', city: 'SAO JOSE DOS CAMPOS', state: 'SP') }

        before do
          create(:atua_manifest, tenant:, code: 41_006, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 10, 27, 6))
          create(:empty_leg, tenant:, plate: 'RVR2C34', next_manifest_code: 41_006, origin: santa_isabel, destination: sao_jose, distance_km: 900)
        end

        def drawn_route_names
          expect(page).to have_css('#fleet_productivity_routes_chart canvas')

          page.evaluate_script(<<~JS)
            (() => {
              const chart = Object.values(Chartkick.charts)[0].getChartObject();
              const { ctx } = chart;
              const names = [];
              const fillText = ctx.fillText;
              ctx.fillText = (text, x, y) => {
                const width = ctx.measureText(text).width;
                const { e, a } = ctx.getTransform();
                const start = (ctx.textAlign === 'right' ? x - width : x) + e / a;
                if (/[A-Z]/.test(text)) names.push([text, start >= 0 && start + width <= chart.width]);
              };
              chart.draw();
              ctx.fillText = fillText;
              return names;
            })()
          JS
        end

        scenario 'writes the whole name of the cities above the bars on a phone screen' do
          use_mobile_screen(width: 360)
          visit fleet_productivity_path(october)

          expect(EmptyLeg.count).to eq(7)
          expect(html_table_to_rows(table: find('#fleet_productivity_routes table'))).to eq(
            [
              ['TRECHO', 'TRECHOS', 'KM VAZIO'],
              ['SANTA ISABEL DO IVAI/PR → SAO JOSE DOS CAMPOS/SP', '1', '900 km'],
              ['IPATINGA/MG → BELO HORIZONTE/MG', '2', '310 km'],
              ['BELO HORIZONTE/MG → IPATINGA/MG', '1', '80 km'],
            ],
          )
          expect(drawn_route_names).to eq([['SAO JOSE DOS CAMPOS/SP', true], ['SANTA ISABEL DO IVAI/PR →', true],
                                           ['IPATINGA/MG → BELO HORIZONTE/MG', true], ['BELO HORIZONTE/MG → IPATINGA/MG', true]])
          expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
        end

        scenario 'keeps the name of the cities beside the bars on a large screen' do
          visit fleet_productivity_path(october)

          expect(EmptyLeg.count).to eq(7)
          expect(html_table_to_rows(table: find('#fleet_productivity_routes table'))).to eq(
            [
              ['TRECHO', 'TRECHOS', 'KM MÉDIO', 'KM VAZIO'],
              ['SANTA ISABEL DO IVAI/PR → SAO JOSE DOS CAMPOS/SP', '1', '900 km', '900 km'],
              ['IPATINGA/MG → BELO HORIZONTE/MG', '2', '155 km', '310 km'],
              ['BELO HORIZONTE/MG → IPATINGA/MG', '1', '80 km', '80 km'],
            ],
          )
          expect(drawn_route_names).to eq([['SANTA ISABEL DO IVAI/PR → SAO JOSE DOS CAMPOS/SP', true],
                                           ['IPATINGA/MG → BELO HORIZONTE/MG', true], ['BELO HORIZONTE/MG → IPATINGA/MG', true]])
        end
      end

      scenario 'keeps the tables inside a phone screen', :js do
        use_mobile_screen(width: 360)
        visit fleet_productivity_path(october)

        expect(EmptyLeg.count).to eq(6)
        within('#fleet_productivity_routes') do
          expect(page).to have_css('td', text: 'IPATINGA/MG → BELO HORIZONTE/MG')
          expect(page).to have_no_css('th', text: 'KM médio')
        end
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end

      context 'when there are more empty routes than fit on a page' do
        before do
          26.times do |index|
            location = create(:location, lookup_key: "|CIDADE #{index}|SP", city: "CIDADE #{index}", state: 'SP')
            create(:atua_manifest, tenant:, code: 50_000 + index, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 10, 21, 6) + index.minutes)
            create(:empty_leg, tenant:, plate: 'RVR2C34', next_manifest_code: 50_000 + index, origin: location, destination: ipatinga, distance_km: 10 + index)
          end
        end

        scenario 'pages each table on its own keeping the filters', :js do
          visit fleet_productivity_path(october)
          within('#fleet_productivity_routes .table-pagination') { click_on '3' }

          expect(page).to have_current_path(fleet_productivity_path(october.merge(empty_routes_page: 3)))
          expect(EmptyLeg.count).to eq(32)
          expect(html_table_to_rows(table: find('#fleet_productivity_routes table')).drop(1).map(&:first))
            .to eq((0..7).reverse_each.map { |index| "CIDADE #{index}/SP → IPATINGA/MG" })
          expect(html_table_to_rows(table: find('#fleet_productivity_regions table')).drop(1).map(&:first))
            .to eq(['Sem macro região', 'VALE DO AÇO/MG'])
        end
      end
    end
  end
end
