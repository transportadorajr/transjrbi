require 'rails_helper'

describe 'Export shipments' do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Cargas de exportação', slug: 'export_shipments') }
  let!(:national) { create(:resource, name: 'Programação de embarques', slug: 'cargo_shipments') }
  let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
  let!(:driver_position) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
  let!(:carioca) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', job_position: driver_position) }
  let!(:tractor) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07') }
  let!(:trailer) { create(:atua_vehicle, tenant:, plate: 'SEB1A22', category: 'Carreta') }

  context 'without a signed in user' do
    scenario 'redirects the listing to the login screen' do
      visit export_shipments_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no shipments' do
      scenario 'shows the empty state message' do
        visit export_shipments_path

        expect(ExportShipment.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end

      scenario 'registers a shipment waiting at the terminal' do
        visit export_shipments_path
        click_on 'Nova Carga de Exportação'
        expect(page).to have_field('Origem', with: 'Foz do Iguaçu/PR', disabled: true)
        select 'Usiminas', from: 'Remetente'
        select 'Aceros PY', from: 'Destinatário'
        select 'Bobina', from: 'Produto'
        fill_in 'Toneladas', with: '37,5'
        fill_in 'Notas fiscais nacionais', with: '492998, 492997'
        fill_in 'Chegada no terminal', with: '2026-12-12'
        fill_in 'Custo aduaneiro', with: '1.250,00'

        expect { click_on 'Cadastrar Carga' }.to change(ExportShipment, :count).by(1).and not_change(CargoShipment, :count)

        shipment = ExportShipment.last
        expect(page).to have_text('Carga de exportação cadastrada com sucesso.')
        expect(shipment).to have_attributes(tenant:, created_by: owner, sender_type: 'usiminas', recipient_type: 'aceros_py', product_type: 'coil',
                                            weight_tons: 37.5, national_invoice_numbers: %w[492998 492997], arrived_on: Date.new(2026, 12, 12),
                                            departed_on: nil, plate: nil, trailer_plate: nil,
                                            employee: nil, argentine_toll_cents: nil, customs_cost_cents: 125_000, freight_cents: nil)
        expect(dl_to_hash('#export_shipment_data')).to eq(
          'Origem' => 'Foz do Iguaçu/PR', 'Remetente' => 'Usiminas', 'Destinatário' => 'Aceros PY', 'País' => 'Paraguai', 'Produto' => 'Bobina',
          'Toneladas' => '37,5 t', 'Notas fiscais nacionais' => '492998, 492997', 'Chegada no terminal' => '12/12/2026', 'Saída do veículo' => '-', 'Placa do cavalo' => '-',
          'Placa da carreta' => '-', 'Motorista' => '-', 'Custo aduaneiro' => 'R$ 1.250,00', 'Valor do frete' => '-',
          'Situação' => 'No terminal', 'Cadastrada por' => 'Bruna Dona em 14/12/2026 09:00'
        )
      end

      scenario 'shows the errors and keeps what was typed' do
        visit new_export_shipment_path
        select 'Arcelor', from: 'Remetente'
        fill_in 'Saída do veículo', with: '2026-12-10'

        expect { click_on 'Cadastrar Carga' }.not_to change(ExportShipment, :count)

        expect(page).to have_text('Destinatário não pode ficar em branco')
        expect(page).to have_text('Notas fiscais nacionais não pode ficar em branco')
        expect(page).to have_text('Placa do cavalo não pode ficar em branco')
        expect(page).to have_text('Saída do veículo não pode ser antes da chegada no terminal')
        expect(page).to have_select('Remetente', selected: 'Arcelor')
      end

      scenario 'registers the departure to Argentina on a phone screen', :js do
        use_mobile_screen
        visit new_export_shipment_path

        select 'Arcelor', from: 'Remetente'
        expect(page).to have_no_field('Pedágio argentino')
        select 'Aceros PY', from: 'Destinatário'
        expect(page).to have_no_field('Pedágio argentino')
        select 'Acindar Mercedes', from: 'Destinatário'
        select 'Vergalhão', from: 'Produto'
        fill_in 'Toneladas', with: '30'
        fill_in 'Notas fiscais nacionais', with: '188082'
        page.execute_script("document.getElementById('export_shipment_arrived_on').value = '2026-12-12'")
        page.execute_script("document.getElementById('export_shipment_departed_on').value = '2026-12-14'")
        { employee_id: 'JOSÉ DA SILVA (CARIOCA)', plate: 'RHJ4E07', trailer_plate: 'SEB1A22' }.each do |field, option|
          within("#export_shipment_#{field}_select") do
            find('.select2-trigger').click
            find('.select2-option', text: option).click
          end
        end
        fill_in 'Pedágio argentino', with: '35000'
        fill_in 'Valor do frete', with: '900000'
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

        expect do
          click_on 'Cadastrar Carga'
          expect(page).to have_text('Carga de exportação cadastrada com sucesso.')
        end.to change(ExportShipment, :count).by(1)

        expect(ExportShipment.last).to have_attributes(sender_type: 'arcelor', recipient_type: 'acindar_mercedes', product_type: 'rebar', weight_tons: 30,
                                                       national_invoice_numbers: %w[188082],
                                                       arrived_on: Date.new(2026, 12, 12), departed_on: Date.new(2026, 12, 14), employee: carioca,
                                                       plate: 'RHJ4E07', trailer_plate: 'SEB1A22', argentine_toll_cents: 35_000,
                                                       freight_cents: 900_000)
      end
    end

    context 'when there are shipments' do
      let!(:waiting) { create(:export_shipment, tenant:, arrived_on: Date.new(2026, 12, 13), weight_tons: 37.5) }
      let!(:departed) do
        create(:export_shipment, tenant:, sender_type: 'usiminas', recipient_type: 'ferropar_py', product_type: 'coil', arrived_on: Date.new(2026, 12, 11),
                                 departed_on: Date.new(2026, 12, 12), employee: carioca, plate: 'RHJ4E07', trailer_plate: 'SEB1A22',
                                 customs_cost_cents: 300_00, freight_cents: 9_000_00, national_invoice_numbers: %w[876481 876482])
      end
      let!(:canceled) { create(:export_shipment, tenant:, recipient_type: 'ferrosider', arrived_on: Date.new(2026, 12, 10), canceled_at: Time.current) }
      let!(:stranger) { create(:export_shipment, tenant: other_tenant, product_type: 'angle_bar') }
      let!(:cargo) do
        create(:cargo_shipment, tenant:, customer_name: 'CARGA NACIONAL', origin_city: create(:city, tenant:, name: 'Maringá', state: 'PR'))
      end

      scenario 'lists only the exports of the tenant from the exports menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Exportações'
          click_on 'Cargas de exportação'
        end

        expect(page).to have_current_path(export_shipments_path)
        expect(ExportShipment.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Chegada', 'Saída', 'Remetente', 'Destinatário', 'Produto', 'Toneladas', 'Cavalo / carreta', 'Situação', 'Ações'],
            ['13/12/2026', '', 'Arcelor Acindar Tablada 13/12/2026 No terminal', 'Acindar Tablada Argentina', 'Fio máquina', '37,5 t', '', 'No terminal',
             'Opções Visualizar Alterar Cancelar'],
            ['11/12/2026', '12/12/2026', 'Usiminas Ferropar PY 11/12/2026 Saiu', 'Ferropar PY Paraguai', 'Bobina', '30 t', 'RHJ4E07 / SEB1A22 JOSÉ DA SILVA (CARIOCA)', 'Saiu',
             'Opções Visualizar Alterar Cancelar'],
            ['10/12/2026', '', 'Arcelor Ferrosider 10/12/2026 Cancelada', 'Ferrosider Argentina', 'Fio máquina', '30 t', '', 'Cancelada', 'Opções Visualizar Alterar Reabrir'],
          ],
        )
        expect(page).to have_css('.counter-card', text: "Cargas\n3")
        expect(page).to have_css('.counter-card', text: "No terminal\n1")
        expect(page).to have_css('.counter-card', text: "Saíram\n1")
        expect(page).to have_css('.counter-card', text: "Canceladas\n1")
        expect(page).to have_no_text('CARGA NACIONAL')
      end

      scenario 'does not mix the exports with the national shipments' do
        visit cargo_shipments_path

        expect(html_table_to_rows.drop(1).map(&:third)).to eq(['CARGA NACIONAL'])
        expect(page).to have_css('.counter-card', text: "Cargas\n1")
        expect(page).to have_no_text('Ferropar PY')
      end

      scenario 'filters by period, sender, country, product and status' do
        visit export_shipments_path
        fill_in 'Chegada de', with: '2026-12-11'
        fill_in 'Chegada até', with: '2026-12-13'
        select 'Usiminas', from: 'Remetente'
        select 'Paraguai', from: 'País'
        select 'Bobina', from: 'Produto'
        select 'Saiu', from: 'Situação'
        click_on 'Aplicar Filtros'

        expect(ExportShipment.count).to eq(4)
        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['11/12/2026'])
        expect(page).to have_css('.counter-card', text: "Cargas\n1")
      end

      scenario 'sorts by each column of the header' do
        expect(ExportShipment.count).to eq(4)
        { arrived_on: ['Ferrosider Argentina', 'Ferropar PY Paraguai', 'Acindar Tablada Argentina'],
          departed_on: ['Ferropar PY Paraguai', 'Acindar Tablada Argentina', 'Ferrosider Argentina'],
          sender: ['Acindar Tablada Argentina', 'Ferrosider Argentina', 'Ferropar PY Paraguai'],
          recipient: ['Acindar Tablada Argentina', 'Ferropar PY Paraguai', 'Ferrosider Argentina'] }.each do |sort, recipients|
          visit export_shipments_path(sort:, direction: 'asc')

          expect(html_table_to_rows.drop(1).map(&:fourth)).to eq(recipients)
        end
      end

      scenario 'shows and changes a shipment without messaging the driver' do
        visit export_shipment_path(departed)
        expect(dl_to_hash('#export_shipment_data')).to eq(
          'Origem' => 'Foz do Iguaçu/PR', 'Remetente' => 'Usiminas', 'Destinatário' => 'Ferropar PY', 'País' => 'Paraguai', 'Produto' => 'Bobina',
          'Toneladas' => '30 t', 'Notas fiscais nacionais' => '876481, 876482', 'Chegada no terminal' => '11/12/2026', 'Saída do veículo' => '12/12/2026', 'Placa do cavalo' => 'RHJ4E07',
          'Placa da carreta' => 'SEB1A22', 'Motorista' => 'JOSÉ DA SILVA (CARIOCA)', 'Custo aduaneiro' => 'R$ 300,00',
          'Valor do frete' => 'R$ 9.000,00', 'Situação' => 'Saiu', 'Cadastrada por' => '14/12/2026 09:00'
        )
        click_on 'Alterar'
        expect(page).to have_field('Valor do frete', with: '9.000,00')
        expect(page).to have_field('Notas fiscais nacionais', with: '876481, 876482')
        fill_in 'Toneladas', with: '32'
        fill_in 'Notas fiscais nacionais', with: '876481, 876483'

        expect { click_on 'Salvar Alterações' }.to not_change(ExportShipment, :count).and not_have_enqueued_job(Whatsapp::SendMessageJob)

        expect(page).to have_text('Carga de exportação atualizada com sucesso.')
        expect(departed.reload).to have_attributes(weight_tons: 32, national_invoice_numbers: %w[876481 876483], employee: carioca, plate: 'RHJ4E07', trailer_plate: 'SEB1A22',
                                                   customs_cost_cents: 300_00, freight_cents: 9_000_00)
      end

      scenario 'cancels and reopens a shipment' do
        visit export_shipment_path(waiting)
        click_on 'Cancelar carga'

        expect(page).to have_text('Carga de exportação cancelada com sucesso.')
        expect(waiting.reload).to be_canceled

        page.driver.submit :patch, cancel_export_shipment_path(waiting), {}
        expect(page).to have_text('Esta carga já está cancelada.')

        click_on 'Reabrir carga'
        expect(page).to have_text('Carga de exportação reaberta com sucesso.')
        expect(waiting.reload).not_to be_canceled
      end

      scenario 'asks for the confirmation before canceling from the listing', :js do
        visit export_shipments_path
        within("#export_shipment_#{waiting.id}") do
          find('.dropdown-toggle').click if has_css?('.dropdown-toggle', wait: 0)
          accept_confirm('Deseja cancelar esta carga de exportação? Ela pode ser reaberta depois.') do
            first("a[href='#{cancel_export_shipment_path(waiting)}']").click
          end
        end

        expect(page).to have_text('Carga de exportação cancelada com sucesso.')
        expect(waiting.reload).to be_canceled
      end

      scenario 'does not remove a shipment' do
        expect { page.driver.submit :delete, export_shipment_path(waiting), {} }.not_to change(ExportShipment, :count)
        expect(page.status_code).to eq(404)
      end

      scenario 'does not open a shipment of another tenant' do
        visit export_shipment_path(stranger)

        expect(page.status_code).to eq(404)
      end

      scenario 'does not cancel a shipment of another tenant' do
        page.driver.submit :patch, cancel_export_shipment_path(stranger), {}

        expect(page.status_code).to eq(404)
        expect(stranger.reload).not_to be_canceled
      end

      scenario 'exports the listing to PDF' do
        visit export_shipments_path(format: :pdf)

        text = PDF::Inspector::Text.analyze(page.body).strings.join
        expect(text).to include('Relatório de Cargas de exportação', 'Ferrosider', 'RHJ4E07', '9.000,00', '876481, 876482')
        expect(text).not_to include('Cantoneira')
      end

      scenario 'exports the listing to Excel', :xlsx_service do
        visit export_shipments_path(format: :xlsx)

        expect(downloaded_xlsx_records.size).to eq(3)
        expect(downloaded_xlsx_records.second).to include(
          'Origem' => 'Foz do Iguaçu/PR', 'Remetente' => 'Usiminas', 'Destinatário' => 'Ferropar PY', 'País' => 'Paraguai', 'Produto' => 'Bobina',
          'Notas fiscais nacionais' => '876481, 876482', 'Motorista' => 'JOSÉ DA SILVA', 'Custo aduaneiro' => 300, 'Valor do frete' => 9000, 'Situação' => 'Saiu'
        )
      end

      scenario 'sorts from the menu of the card on a phone screen', :js do
        use_mobile_screen
        visit export_shipments_path
        within('#export_shipments_listing .table-card-header') do
          click_on 'Ordenar por'
          click_on 'Destinatário'
        end

        expect(page).to have_current_path(export_shipments_path(sort: 'recipient', direction: 'asc'))
        expect(all('#export_shipments_listing tbody tr').pluck(:id))
          .to eq([waiting, departed, canceled].map { |shipment| "export_shipment_#{shipment.id}" })
      end

      scenario 'shows only the essential columns on a phone screen', :js do
        use_mobile_screen(width: 360, height: 800)
        visit export_shipments_path

        within('#export_shipments_listing') do
          expect(page).to have_css('th', text: 'REMETENTE')
          expect(page).to have_css('.badge', text: 'No terminal')
          expect(page).to have_no_css('th', text: 'SITUAÇÃO')
          expect(page).to have_css('small', text: 'Ferropar PY')
          expect(page).to have_no_css('th', text: 'DESTINATÁRIO')
          expect(page).to have_no_css('th', text: 'CHEGADA')
          expect(page.evaluate_script("(table => table.scrollWidth <= table.clientWidth)(document.querySelector('.table-responsive'))")).to be(true)
          expect(page).to have_no_css('th', text: 'PRODUTO')
          expect(page).to have_no_css('th', text: 'CAVALO / CARRETA')
        end
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    context 'when there is more than one page' do
      before { create_list(:export_shipment, Kaminari.config.default_per_page + 1, tenant:) }

      scenario 'paginates the listing' do
        expect(ExportShipment.count).to eq(Kaminari.config.default_per_page + 1)
        visit export_shipments_path(sender: 'arcelor')
        expect(html_table_to_rows.size).to eq(Kaminari.config.default_per_page + 1)

        visit export_shipments_path(sender: 'arcelor', page: 2)
        expect(html_table_to_rows.size).to eq(2)
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, user_type: :operator) }
    let!(:shipment) { create(:export_shipment, tenant:, customs_cost_cents: 300_00, freight_cents: 9_000_00) }

    before { login_as(operator, scope: :user) }

    context 'without access to the exports' do
      let!(:access) { create(:access, user: operator, resource: national, reads: true, creates: true) }

      scenario 'cannot open the listing nor register' do
        visit export_shipments_path
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')

        expect { page.driver.submit :post, export_shipments_path, { export_shipment: { sender_type: 'arcelor' } } }.not_to change(ExportShipment, :count)
      end
    end

    context 'with read access' do
      let!(:access) { create(:access, user: operator, resource:, reads: true, creates: false) }

      scenario 'sees the shipments without the actions that change them' do
        visit export_shipments_path
        expect(ExportShipment.count).to eq(1)
        expect(html_table_to_rows).to eq(
          [
            ['Chegada', 'Saída', 'Remetente', 'Destinatário', 'Produto', 'Toneladas', 'Cavalo / carreta', 'Situação', 'Ações'],
            ['14/12/2026', '', 'Arcelor Acindar Tablada 14/12/2026 No terminal', 'Acindar Tablada Argentina', 'Fio máquina', '30 t', '', 'No terminal', ''],
          ],
        )
        expect(page).to have_no_link('Nova Carga de Exportação')

        page.driver.submit :patch, cancel_export_shipment_path(shipment), {}
        expect(shipment.reload).not_to be_canceled
      end
    end

    context 'with write access but without the freight' do
      let!(:access) { create(:access, user: operator, resource:, reads: true, creates: true) }

      scenario 'does not see the freight and keeps it when changing the shipment' do
        visit export_shipment_path(shipment)
        expect(dl_to_hash('#export_shipment_data')).to include('Custo aduaneiro' => 'R$ 300,00')
        expect(page).to have_no_text('Valor do frete')

        click_on 'Alterar'
        expect(page.html).not_to include('9.000,00')
        fill_in 'Toneladas', with: '31'
        click_on 'Salvar Alterações'
        expect(shipment.reload).to have_attributes(weight_tons: 31, freight_cents: 9_000_00)

        page.driver.submit :patch, export_shipment_path(shipment), { export_shipment: { weight_tons: '31', freight: '1,00' } }
        expect(shipment.reload.freight_cents).to eq(9_000_00)

        visit export_shipments_path(format: :pdf)
        expect(PDF::Inspector::Text.analyze(page.body).strings.join).not_to match(/Valor do frete|9\.000,00/)
      end
    end
  end
end
