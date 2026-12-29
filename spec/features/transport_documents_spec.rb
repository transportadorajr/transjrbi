require 'rails_helper'

describe 'Transport documents' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'CT-es', slug: 'transport_documents', writable: false) }

  context 'without a signed in user' do
    let!(:transport_document) { create(:atua_transport_document, tenant:) }

    scenario 'redirects the listing to the login screen' do
      visit transport_documents_path

      expect(page).to have_current_path(new_user_session_path)
    end

    scenario 'redirects the details to the login screen' do
      visit transport_document_path(transport_document)

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no transport documents' do
      scenario 'shows the empty state message' do
        visit transport_documents_path

        expect(Atua::TransportDocument.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when there are transport documents' do
      let!(:authorized) do
        create(:atua_transport_document, tenant:, number: '74130', sender_name: 'USIMINAS', issued_at: Time.zone.local(2026, 10, 1, 16, 45),
                                         posted_on: Date.new(2026, 10, 1), origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Betim', destination_state: 'MG',
                                         plate: 'EXU0F72', freight_cents: 55_504)
      end
      let!(:canceled) do
        create(:atua_transport_document, tenant:, number: '74131', sender_name: 'GERDAU', issued_at: Time.zone.local(2026, 10, 5, 8),
                                         posted_on: Date.new(2026, 10, 5), canceled_at: Time.zone.local(2026, 10, 5, 9), plate: 'RHJ4E07', freight_cents: 120_000)
      end
      let!(:removed) { create(:atua_transport_document, tenant:, number: '74132', removed_from_atua_at: Time.current) }
      let!(:stranger) { create(:atua_transport_document, tenant: other_tenant, number: '74133') }

      scenario 'lists the active and valid transport documents of the tenant from the tax menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Fiscal'
          click_on 'CT-es'
        end

        expect(page).to have_current_path(transport_documents_path)
        expect(Atua::TransportDocument.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'],
            ['74130 - EXU0F72 Tipo do documento CT-e Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem Ipatinga/MG Destino Betim/MG', 'EXU0F72', '01/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', '-', 'R$ 555,04', ''],
          ],
        )
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 1'])
        expect(page).to have_text('1 registro')
        expect(page).to have_link(href: transport_document_path(authorized, return_to: transport_documents_path), title: 'Visualizar')
        expect(page).to have_no_text('74131')
        expect(page).to have_no_text('74132')
        expect(page).to have_no_text('74133')
        expect(page).to have_no_link('Novo')
      end

      scenario 'filters the transport documents by number' do
        visit transport_documents_path
        fill_in 'Número do CT-e', with: '74130'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'],
            ['74130 - EXU0F72 Tipo do documento CT-e Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem Ipatinga/MG Destino Betim/MG', 'EXU0F72', '01/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', '-', 'R$ 555,04', ''],
          ],
        )
      end

      scenario 'filters the transport documents by plate and period' do
        visit transport_documents_path
        fill_in 'Placa', with: 'exu-0f72'
        fill_in 'Data inicial', with: '2026-10-01'
        fill_in 'Data final', with: '2026-10-31'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'],
            ['74130 - EXU0F72 Tipo do documento CT-e Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem Ipatinga/MG Destino Betim/MG', 'EXU0F72', '01/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', '-', 'R$ 555,04', ''],
          ],
        )
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 1'])
      end

      scenario 'does not list a canceled transport document even when the filters match it' do
        visit transport_documents_path(plate: 'RHJ4E07')

        expect(page).to have_text('Nenhum registro encontrado')
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 0'])
      end

      scenario 'does not offer a filter by situation' do
        visit transport_documents_path

        within('#filtersModal') { expect(page).to have_no_select('Situação') }
        expect(page).to have_no_css('th', text: 'Situação')
      end

      scenario 'does not show a transport document removed from Atua' do
        visit transport_document_path(removed)

        expect(page.status_code).to eq(404)
      end

      scenario 'does not show a transport document of another tenant' do
        visit transport_document_path(stranger)

        expect(page.status_code).to eq(404)
      end

      scenario 'has no route to create a transport document' do
        expect { page.driver.submit :post, transport_documents_path, {} }.not_to change(Atua::TransportDocument, :count)

        expect(page.status_code).to eq(404)
      end

      scenario 'has no route to remove a transport document' do
        expect { page.driver.submit :delete, transport_document_path(authorized), {} }.not_to change(Atua::TransportDocument, :count)

        expect(page.status_code).to eq(404)
      end
    end

    context 'when there are transport documents of different weeks, customers and vehicles' do
      let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
      let!(:usiminas_customer) { create(:atua_customer, tenant:, code: 7100, name: 'USIMINAS IPATINGA', customer_group: usiminas) }
      let!(:loose_customer) { create(:atua_customer, tenant:, code: 7300, name: 'AVULSO', customer_group: nil) }
      let(:table_header) { ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'] }
      let(:groups_table) { find('#listing_groups table') }
      let(:documents_table) { find('.table-card:not(#listing_groups) table') }

      before do
        create(:atua_transport_document, tenant:, number: '74201', posted_on: Date.new(2026, 10, 19), plate: 'EXU0F72', taker_code: 7100,
                                         taker_name: 'USIMINAS IPATINGA', origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Betim',
                                         destination_state: 'MG', freight_cents: 100_000)
        create(:atua_transport_document, tenant:, number: '74202', posted_on: Date.new(2026, 10, 20), plate: 'RHJ4E07', taker_code: 7300,
                                         taker_name: 'AVULSO', origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Betim',
                                         destination_state: 'MG', freight_cents: 300_000)
        create(:atua_transport_document, tenant:, number: '74203', posted_on: Date.new(2026, 10, 12), plate: 'EXU0F72', taker_code: 7100,
                                         taker_name: 'USIMINAS IPATINGA', origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Betim',
                                         destination_state: 'MG', freight_cents: 50_000)
        create(:atua_transport_document, tenant: other_tenant, number: '74204', posted_on: Date.new(2026, 10, 20), plate: 'EXU0F72', freight_cents: 900_000)
      end

      scenario 'filters the transport documents of the current week with one tap' do
        travel_to(Date.new(2026, 10, 21)) do
          visit transport_documents_path
          click_on 'Sem. atual'

          expect(Atua::TransportDocument.count).to eq(4)
          expect(page).to have_current_path(transport_documents_path(end_date: '2026-10-24', start_date: '2026-10-18'))
          expect(page).to have_css('.dashboard-segmented .btn-primary', text: 'Sem. atual')
          expect(html_table_to_rows).to eq(
            [
              table_header,
              ['74202 - RHJ4E07 Tipo do documento CT-e Lançado em 20/10/2026 Emitido em 01/10/2026 Frete bruto R$ 3.000,00 Motorista - Grupo de clientes AVULSO Origem Ipatinga/MG Destino Betim/MG', 'RHJ4E07', '20/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', 'AVULSO', 'R$ 3.000,00', ''],
              ['74201 - EXU0F72 Tipo do documento CT-e Lançado em 19/10/2026 Emitido em 01/10/2026 Frete bruto R$ 1.000,00 Motorista - Grupo de clientes USIMINAS Origem Ipatinga/MG Destino Betim/MG', 'EXU0F72', '19/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', 'USIMINAS', 'R$ 1.000,00', ''],
            ],
          )

          click_on 'Sem. passada'

          expect(html_table_to_rows).to eq(
            [table_header, ['74203 - EXU0F72 Tipo do documento CT-e Lançado em 12/10/2026 Emitido em 01/10/2026 Frete bruto R$ 500,00 Motorista - Grupo de clientes USIMINAS Origem Ipatinga/MG Destino Betim/MG', 'EXU0F72', '12/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', 'USIMINAS', 'R$ 500,00', '']],
          )
        end
      end

      scenario 'groups the transport documents by customer group and filters the list by the tapped group' do
        visit transport_documents_path(start_date: '2026-10-18', end_date: '2026-10-24')
        within('.dashboard-segmented', text: 'Grupo de clientes') { click_on 'Grupo de clientes' }

        expect(page).to have_css('#listing_groups .table-card-title', text: 'Resumo por grupo de clientes')
        expect(html_table_to_rows(table: groups_table)).to eq(
          [
            ['Grupo de clientes', 'CT-es', 'Frete bruto'],
            ['Sem grupo', '1', 'R$ 3.000,00'],
            ['USIMINAS', '1', 'R$ 1.000,00'],
            ['Total', '2', 'R$ 4.000,00'],
          ],
        )

        within('#listing_groups') { click_on 'USIMINAS' }

        expect(page).to have_current_path(transport_documents_path(customer_group_id: usiminas.id, dimension: 'customer_group', end_date: '2026-10-24',
                                                                   start_date: '2026-10-18'))
        expect(html_table_to_rows(table: documents_table)).to eq(
          [table_header, ['74201 - EXU0F72 Tipo do documento CT-e Lançado em 19/10/2026 Emitido em 01/10/2026 Frete bruto R$ 1.000,00 Motorista - Grupo de clientes USIMINAS Origem Ipatinga/MG Destino Betim/MG', 'EXU0F72', '19/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', 'USIMINAS', 'R$ 1.000,00', '']],
        )
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 1'])
      end

      scenario 'groups the transport documents by vehicle and hides the summary when the grouping is tapped again' do
        visit transport_documents_path(dimension: 'vehicle')

        expect(html_table_to_rows(table: groups_table)).to eq(
          [['Veículo', 'CT-es', 'Frete bruto'], ['RHJ4E07', '1', 'R$ 3.000,00'], ['EXU0F72', '2', 'R$ 1.500,00'], ['Total', '3', 'R$ 4.500,00']],
        )

        within('#listing_groups') { click_on 'EXU0F72' }

        expect(all('tbody .table-identity a').map(&:text)).to eq(['74201 - EXU0F72', '74203 - EXU0F72'])

        within('.dashboard-segmented', text: 'Veículo') { click_on 'Veículo' }

        expect(page).to have_current_path(transport_documents_path(plate: 'EXU0F72'))
        expect(page).to have_no_css('#listing_groups')
      end

      scenario 'keeps the grouping when the filters of the modal are applied' do
        visit transport_documents_path(dimension: 'customer')
        fill_in 'Placa', with: 'RHJ4E07'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows(table: groups_table)).to eq(
          [['Cliente', 'CT-es', 'Frete bruto'], ['AVULSO', '1', 'R$ 3.000,00'], ['Total', '1', 'R$ 3.000,00']],
        )
      end

      scenario 'ignores an unknown grouping' do
        visit transport_documents_path(dimension: 'origin')

        expect(all('tbody .table-identity a').map(&:text)).to eq(['74202 - RHJ4E07', '74201 - EXU0F72', '74203 - EXU0F72'])
        expect(page).to have_no_css('#listing_groups')
      end

      context 'when a transport document is opened from the filtered listing' do
        let!(:filtered) { Atua::TransportDocument.find_by!(tenant:, number: '74202') }

        scenario 'goes back to the same day, vehicle and grouping' do
          travel_to(Time.zone.local(2026, 10, 20, 12)) do
            visit transport_documents_path
            click_on 'Hoje'
            within('.dashboard-segmented', text: 'Veículo') { click_on 'Veículo' }
            within('#listing_groups') { click_on 'RHJ4E07' }
            listing_path = transport_documents_path(dimension: 'vehicle', end_date: '2026-10-20', plate: 'RHJ4E07', start_date: '2026-10-20')
            listing_rows = html_table_to_rows(table: documents_table)

            expect(Atua::TransportDocument.count).to eq(4)
            expect(page).to have_current_path(listing_path)
            expect(listing_rows).to eq(
              [table_header, ['74202 - RHJ4E07 Tipo do documento CT-e Lançado em 20/10/2026 Emitido em 01/10/2026 Frete bruto R$ 3.000,00 Motorista - Grupo de clientes AVULSO Origem Ipatinga/MG Destino Betim/MG', 'RHJ4E07', '20/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', 'AVULSO', 'R$ 3.000,00', '']],
            )

            click_on '74202 - RHJ4E07'

            expect(page).to have_current_path(transport_document_path(filtered, return_to: listing_path))

            click_on 'Voltar para CT-es'

            expect(page).to have_current_path(listing_path)
            expect(html_table_to_rows(table: groups_table)).to eq(
              [['Veículo', 'CT-es', 'Frete bruto'], ['RHJ4E07', '1', 'R$ 3.000,00'], ['Total', '1', 'R$ 3.000,00']],
            )
            expect(html_table_to_rows(table: documents_table)).to eq(listing_rows)
          end
        end

        context 'when the listing has more than one page' do
          let!(:cheaper_documents) do
            Array.new(8) do |index|
              create(:atua_transport_document, tenant:, number: "7430#{index}", posted_on: Date.new(2026, 10, 14), plate: 'EXU0F72', taker_code: 7300,
                                               taker_name: 'AVULSO', origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Betim',
                                               destination_state: 'MG', freight_cents: (index + 1) * 1_000)
            end
          end
          let(:listing_path) { transport_documents_path(direction: 'desc', page: 2, sort: 'gross') }
          let(:second_page_rows) do
            [table_header, ['74300 - EXU0F72 Tipo do documento CT-e Lançado em 14/10/2026 Emitido em 01/10/2026 Frete bruto R$ 10,00 Motorista - Grupo de clientes AVULSO Origem Ipatinga/MG Destino Betim/MG', 'EXU0F72', '14/10/2026', '01/10/2026', '-', 'Ipatinga/MG', 'Betim/MG', 'AVULSO', 'R$ 10,00', '']]
          end

          scenario 'goes back to the same page and sort from the actions menu' do
            visit listing_path

            expect(Atua::TransportDocument.count).to eq(12)
            expect(html_table_to_rows).to eq(second_page_rows)

            click_on 'Visualizar'

            expect(page).to have_current_path(transport_document_path(cheaper_documents.first, return_to: listing_path))

            click_on 'Voltar para CT-es'

            expect(page).to have_current_path(listing_path)
            expect(html_table_to_rows).to eq(second_page_rows)
          end
        end

        scenario 'goes back to the whole listing when opened directly' do
          visit transport_document_path(filtered)

          expect(page).to have_link(href: transport_documents_path, class: 'btn-back')
        end

        scenario 'ignores an origin outside the app' do
          visit transport_document_path(filtered, return_to: '//evil.example.com/ctes')

          expect(page).to have_link(href: transport_documents_path, class: 'btn-back')
        end
      end

      context 'with access to the freight expenses' do
        let!(:freight_expenses_resource) { create(:resource, name: 'Despesas de frete', slug: 'freight_expenses', writable: false) }

        before { create(:freight_expense, tenant:, transport_document: Atua::TransportDocument.find_by(number: '74202'), amount_cents: 100_000) }

        scenario 'shows the net freight of each group' do
          visit transport_documents_path(dimension: 'driver')

          expect(FreightExpense.count).to eq(1)
          expect(html_table_to_rows(table: groups_table)).to eq(
            [['Motorista', 'CT-es', 'Frete bruto', 'Frete líquido'], ['Sem motorista', '3', 'R$ 4.500,00', 'R$ 3.500,00'],
             ['Total', '3', 'R$ 4.500,00', 'R$ 3.500,00']],
          )
        end
      end

      scenario 'stacks the quick filters and the summary on a phone without scrolling the page sideways', :js do
        use_mobile_screen
        visit transport_documents_path(dimension: 'customer_group')

        expect(page).to have_css('#listing_groups')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    context 'when a transport document may have received a correction letter in Atua' do
      let!(:transport_document) do
        create(:atua_transport_document, tenant:, number: '74130', issued_at: Time.zone.local(2026, 10, 1, 16, 45))
      end

      context 'with the Atua import enabled for the company', flipper: { atua_import: :tenant } do
        scenario 'enqueues the import of the transport documents issued on the same day' do
          visit transport_document_path(transport_document)

          expect(page).to have_css("form[action='#{resync_transport_document_path(transport_document)}'] button[data-turbo-confirm]")

          expect { click_on 'Sincronizar o dia' }.to have_enqueued_job(Atua::ImportReportJob)
            .with(tenant.id, 'transport_documents', Date.new(2026, 10, 1), Date.new(2026, 10, 1))

          expect(page).to have_current_path(transport_document_path(transport_document))
          expect(page).to have_text('Sincronização dos CT-es emitidos em 01/10/2026 enfileirada. Ela roda em segundo plano.')
        end

        scenario 'keeps the filters of the listing after the resync' do
          listing_path = transport_documents_path(plate: transport_document.plate)

          visit transport_document_path(transport_document, return_to: listing_path)
          expect { click_on 'Sincronizar o dia' }.to have_enqueued_job(Atua::ImportReportJob)

          expect(page).to have_current_path(transport_document_path(transport_document, return_to: listing_path))
          expect(page).to have_link(href: listing_path, class: 'btn-back')
        end

        scenario 'cannot resync a transport document of another tenant' do
          stranger = create(:atua_transport_document, tenant: other_tenant, number: '99001')

          expect { page.driver.submit :post, resync_transport_document_path(stranger), {} }.not_to have_enqueued_job(Atua::ImportReportJob)

          expect(page.status_code).to eq(404)
        end
      end

      context 'without the Atua import enabled for the company' do
        scenario 'does not offer the resync' do
          visit transport_document_path(transport_document)

          expect(page).to have_css('h1.page-title', text: 'CT-e 74130')
          expect(page).to have_no_button('Sincronizar o dia')
        end

        scenario 'does not enqueue the import through a forged request' do
          expect { page.driver.submit :post, resync_transport_document_path(transport_document), {} }.not_to have_enqueued_job(Atua::ImportReportJob)

          expect(page).to have_current_path(transport_document_path(transport_document))
          expect(page).to have_text('Não é possível sincronizar este CT-e com a Atua.')
        end
      end
    end

    context 'when a truck of the company was sold' do
      let!(:freight) do
        create(:atua_transport_document, tenant:, number: '74130', sender_name: 'USIMINAS', posted_on: Date.new(2026, 10, 1), plate: 'EXU0F72',
                                         freight_cents: 55_504)
      end
      let!(:vehicle_sale) do
        create(:atua_transport_document, tenant:, number: '3649', document_kind: 'ce', vehicle_sale: true, sender_name: 'TRANSJR TRANSPORTADORA LTDA',
                                         taker_name: 'M J K TRANSPORTES & CIA LTDA', posted_on: Date.new(2026, 10, 5), plate: 'RHD5F24',
                                         freight_cents: 71_818_500, goods_value_cents: 71_818_500)
      end
      let!(:freight_expenses_resource) { create(:resource, name: 'Despesas de frete', slug: 'freight_expenses', writable: false) }

      scenario 'leaves the vehicle sale out of the listing and of the valid count' do
        visit transport_documents_path

        expect(Atua::TransportDocument.count).to eq(2)
        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Frete líquido', 'Ações'],
            ['74130 - EXU0F72 Tipo do documento CT-e Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 555,04 Frete líquido R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', 'EXU0F72', '01/10/2026', '01/10/2026', '-', '-', '-', '-', 'R$ 555,04', 'R$ 555,04', ''],
          ],
        )
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 1'])
        expect(page).to have_no_text('3649')
      end

      scenario 'tells on the details that the document is a vehicle sale and shows no net freight' do
        visit transport_document_path(vehicle_sale)

        expect(page).to have_css('h1.page-title', text: 'CE 3649')
        expect(page).to have_title('CE 3649')
        expect(dl_to_hash('#document_data')).to include('Tipo do documento' => 'CE Venda de veículo')
        expect(page).to have_no_css('#transport_document_net_freight')
      end
    end

    context 'when there are CT-es and CEs' do
      let!(:cte) do
        create(:atua_transport_document, tenant:, number: '74130', document_kind: 'cte', sender_name: 'USIMINAS', posted_on: Date.new(2026, 10, 2),
                                         plate: 'EXU0F72', freight_cents: 55_504)
      end
      let!(:ce) do
        create(:atua_transport_document, tenant:, number: '4526', document_kind: 'ce', sender_name: 'GERDAU', posted_on: Date.new(2026, 10, 1),
                                         plate: 'RHJ4E07', freight_cents: 120_000)
      end

      let(:table_header) { ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'] }
      let(:cte_row) { ['74130 - EXU0F72 Tipo do documento CT-e Lançado em 02/10/2026 Emitido em 01/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', 'EXU0F72', '02/10/2026', '01/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''] }
      let(:ce_row) { ['4526 - RHJ4E07 Tipo do documento CE Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 1.200,00 Motorista - Grupo de clientes - Origem - Destino -', 'RHJ4E07', '01/10/2026', '01/10/2026', '-', '-', '-', '-', 'R$ 1.200,00', ''] }

      scenario 'identifies the type of each document on the listing' do
        visit transport_documents_path

        expect(Atua::TransportDocument.count).to eq(2)
        expect(html_table_to_rows).to eq([table_header, cte_row, ce_row])
      end

      scenario 'filters the listing by CE' do
        visit transport_documents_path
        select 'CE', from: 'Tipo do documento'
        click_on 'Aplicar Filtros'

        expect(page).to have_current_path(transport_documents_path, ignore_query: true)
        expect(html_table_to_rows).to eq([table_header, ce_row])
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 1'])
      end

      scenario 'filters the listing by CT-e' do
        visit transport_documents_path
        select 'CT-e', from: 'Tipo do documento'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows).to eq([table_header, cte_row])
      end

      scenario 'shows the document type on a phone', :js do
        use_mobile_screen
        visit transport_documents_path

        within("#atua_transport_document_#{ce.id}") { expect(page).to have_css('td', text: 'CE', visible: :visible) }
      end
    end

    context 'when transport documents have different drivers and customer groups' do
      let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
      let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
      let!(:usiminas_customer) { create(:atua_customer, tenant:, code: 7100, customer_group: usiminas) }
      let!(:gerdau_customer) { create(:atua_customer, tenant:, code: 7200, customer_group: gerdau) }
      let!(:jose_trip) do
        create(:atua_transport_document, tenant:, number: '75001', posted_on: Date.new(2026, 10, 3), plate: 'RVR2C34', freight_cents: 10_000,
                                         driver_code: 10, driver_name: 'JOSE SILVA', taker_code: usiminas_customer.code)
      end
      let!(:maria_usiminas_trip) do
        create(:atua_transport_document, tenant:, number: '75002', posted_on: Date.new(2026, 10, 2), plate: 'RVR8J90', freight_cents: 20_000,
                                         driver_code: 20, driver_name: 'MARIA SOUZA', taker_code: usiminas_customer.code)
      end
      let!(:maria_gerdau_trip) do
        create(:atua_transport_document, tenant:, number: '75003', posted_on: Date.new(2026, 10, 1), plate: 'RVR8J90', freight_cents: 30_000,
                                         driver_code: 20, driver_name: 'MARIA SOUZA', taker_code: gerdau_customer.code)
      end

      let(:table_header) { ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'] }
      let(:jose_row) { ['75001 - RVR2C34 Tipo do documento CT-e Lançado em 03/10/2026 Emitido em 01/10/2026 Frete bruto R$ 100,00 Motorista JOSE SILVA Grupo de clientes USIMINAS Origem - Destino -', 'RVR2C34', '03/10/2026', '01/10/2026', 'JOSE SILVA', '-', '-', 'USIMINAS', 'R$ 100,00', ''] }
      let(:maria_usiminas_row) { ['75002 - RVR8J90 Tipo do documento CT-e Lançado em 02/10/2026 Emitido em 01/10/2026 Frete bruto R$ 200,00 Motorista MARIA SOUZA Grupo de clientes USIMINAS Origem - Destino -', 'RVR8J90', '02/10/2026', '01/10/2026', 'MARIA SOUZA', '-', '-', 'USIMINAS', 'R$ 200,00', ''] }
      let(:maria_gerdau_row) { ['75003 - RVR8J90 Tipo do documento CT-e Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 300,00 Motorista MARIA SOUZA Grupo de clientes GERDAU Origem - Destino -', 'RVR8J90', '01/10/2026', '01/10/2026', 'MARIA SOUZA', '-', '-', 'GERDAU', 'R$ 300,00', ''] }

      scenario 'filters the transport documents by driver' do
        visit transport_documents_path(driver_code: 20)

        expect(Atua::TransportDocument.count).to eq(3)
        expect(html_table_to_rows).to eq([table_header, maria_usiminas_row, maria_gerdau_row])
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 2'])
      end

      scenario 'filters the transport documents by customer group' do
        visit transport_documents_path(customer_group_id: usiminas.id)

        expect(html_table_to_rows).to eq([table_header, jose_row, maria_usiminas_row])
        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 2'])
      end

      scenario 'combines the driver and the customer group filters' do
        visit transport_documents_path(driver_code: 20, customer_group_id: usiminas.id)

        expect(html_table_to_rows).to eq([table_header, maria_usiminas_row])
      end

      scenario 'filters the transport documents by customer' do
        visit transport_documents_path(customer_code: gerdau_customer.code)

        expect(html_table_to_rows).to eq([table_header, maria_gerdau_row])
      end

      scenario 'ignores the driver and the customer group filters left blank' do
        visit transport_documents_path(driver_code: '', customer_group_id: '')

        expect(html_table_to_rows).to eq([table_header, jose_row, maria_usiminas_row, maria_gerdau_row])
      end

      context 'when a driver is registered with a display name' do
        let!(:maria) { create(:driver, tenant:, code: 20, display_name: 'MARIA') }

        scenario 'shows the registered display name of the driver' do
          visit transport_documents_path(driver_code: 20)

          expect(Driver.count).to eq(1)
          expect(html_table_to_rows).to eq(
            [
              table_header,
              ['75002 - RVR8J90 Tipo do documento CT-e Lançado em 02/10/2026 Emitido em 01/10/2026 Frete bruto R$ 200,00 Motorista MARIA Grupo de clientes USIMINAS Origem - Destino -', 'RVR8J90', '02/10/2026', '01/10/2026', 'MARIA', '-', '-', 'USIMINAS', 'R$ 200,00', ''],
              ['75003 - RVR8J90 Tipo do documento CT-e Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 300,00 Motorista MARIA Grupo de clientes GERDAU Origem - Destino -', 'RVR8J90', '01/10/2026', '01/10/2026', 'MARIA', '-', '-', 'GERDAU', 'R$ 300,00', ''],
            ],
          )
        end

        scenario 'exports the registered display name of the driver and the split route to the PDF' do
          maria_usiminas_trip.update!(origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Santos', destination_state: 'SP')

          visit transport_documents_path(format: :pdf, driver_code: 20)

          text = PDF::Inspector::Text.analyze(page.body).strings.join(' ')
          expect(text).to include('Origem', 'Destino', 'Ipatinga/MG', 'Santos/SP', 'MARIA')
          expect(text).not_to include('MARIA SOUZA', 'Origem / Destino')
        end
      end
    end

    context 'when transport documents were launched in a different order than they were issued' do
      let!(:issued_first_launched_last) do
        create(:atua_transport_document, tenant:, number: '74140', issued_at: Time.zone.local(2026, 10, 1, 9), posted_on: Date.new(2026, 10, 20))
      end
      let!(:issued_last_launched_first) do
        create(:atua_transport_document, tenant:, number: '74141', issued_at: Time.zone.local(2026, 10, 15, 9), posted_on: Date.new(2026, 10, 3))
      end
      let!(:issued_between_launched_between) do
        create(:atua_transport_document, tenant:, number: '74142', issued_at: Time.zone.local(2026, 10, 10, 9), posted_on: Date.new(2026, 10, 10))
      end

      scenario 'lists the most recently launched transport documents first' do
        visit transport_documents_path

        expect(Atua::TransportDocument.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'],
            ['74140 Tipo do documento CT-e Lançado em 20/10/2026 Emitido em 01/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '-', '20/10/2026', '01/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
            ['74142 Tipo do documento CT-e Lançado em 10/10/2026 Emitido em 10/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '-', '10/10/2026', '10/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
            ['74141 Tipo do documento CT-e Lançado em 03/10/2026 Emitido em 15/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '-', '03/10/2026', '15/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
          ],
        )
      end

      scenario 'filters the transport documents by the launch period instead of the emission' do
        visit transport_documents_path
        fill_in 'Data inicial', with: '2026-10-01'
        fill_in 'Data final', with: '2026-10-12'
        click_on 'Aplicar Filtros'

        expect(Atua::TransportDocument.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'],
            ['74142 Tipo do documento CT-e Lançado em 10/10/2026 Emitido em 10/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '-', '10/10/2026', '10/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
            ['74141 Tipo do documento CT-e Lançado em 03/10/2026 Emitido em 15/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '-', '03/10/2026', '15/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
          ],
        )
      end

      scenario 'filters the transport documents by the emission period and keeps the choice on the quick filters' do
        visit transport_documents_path
        select 'Data de emissão', from: 'Período por'
        fill_in 'Data inicial', with: '2026-10-10'
        fill_in 'Data final', with: '2026-10-15'
        click_on 'Aplicar Filtros'

        expect(Atua::TransportDocument.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'],
            ['74142 Tipo do documento CT-e Lançado em 10/10/2026 Emitido em 10/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '-', '10/10/2026', '10/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
            ['74141 Tipo do documento CT-e Lançado em 03/10/2026 Emitido em 15/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '-', '03/10/2026', '15/10/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
          ],
        )
        expect(page).to have_select('Período por', selected: 'Data de emissão')

        click_on 'Sem. atual'

        expect(page).to have_current_path(/period_type=issued/)
      end

      context 'when a transport document was launched the day before it was issued' do
        let!(:launched_before) do
          create(:atua_transport_document, tenant:, number: '75840', plate: 'BAO4A07', posted_on: Date.new(2026, 11, 25),
                                           issued_at: Time.zone.local(2026, 11, 26, 8))
        end

        scenario 'finds it on each date only by the matching period type' do
          expect(Atua::TransportDocument.count).to eq(4)
          { 'posted' => '2026-11-25', 'issued' => '2026-11-26' }.each do |period_type, date|
            visit transport_documents_path(period_type:, start_date: date, end_date: date)
            expect(html_table_to_rows).to eq(
              [
                ['Número', 'Placa', 'Lançado em', 'Emitido em', 'Motorista', 'Origem', 'Destino', 'Grupo de clientes', 'Frete bruto', 'Ações'],
                ['75840 - BAO4A07 Tipo do documento CT-e Lançado em 25/11/2026 Emitido em 26/11/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', 'BAO4A07', '25/11/2026', '26/11/2026', '-', '-', '-', '-', 'R$ 555,04', ''],
              ],
            )
          end

          { 'posted' => '2026-11-26', 'issued' => '2026-11-25' }.each do |period_type, date|
            visit transport_documents_path(period_type:, start_date: date, end_date: date)
            expect(page).to have_text('Nenhum registro encontrado')
          end
        end

        scenario 'shows both dates on a phone without scrolling the page sideways', :js do
          visit transport_documents_path(number: launched_before.number)
          use_mobile_screen

          expect(dl_to_hash('.transport-document-mobile-details')).to eq(
            'Tipo do documento' => 'CT-e', 'Lançado em' => '25/11/2026', 'Emitido em' => '26/11/2026', 'Frete bruto' => 'R$ 555,04',
            'Motorista' => '-', 'Grupo de clientes' => '-', 'Origem' => '-', 'Destino' => '-'
          )
          expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
        end
      end
    end

    context 'when a transport document has every detail and a manifest' do
      let!(:manifests_resource) { create(:resource, name: 'Manifestos', slug: 'manifests', writable: false) }
      let!(:transport_document) do
        create(:atua_transport_document,
               tenant:, code: 80_842, number: '74130', series: 1, document_kind: 'cte', access_key: '31261000000000000000570010000741301000000000',
               issued_at: Time.zone.local(2026, 10, 1, 16, 45), posted_on: Date.new(2026, 10, 2), cte_status: 'Autorizado', issue_kind: 'Normal',
               service_kind: 'Normal', cfop: 6352, branch_name: 'JR TRANSPORTES',
               sender_name: 'USIMINAS', sender_document: '60.894.730/0001-05', recipient_name: 'FIAT', recipient_document: '16.701.716/0001-56',
               payer_name: 'USIMINAS', payer_document: '60.894.730/0001-05', taker_name: 'USIMINAS',
               origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Betim', destination_state: 'MG', plate: 'EXU0F72',
               trailer_plate: 'BEV4G50', driver_name: 'José Motorista', distance_km: BigDecimal('230.5'), weight_kg: BigDecimal('19170'),
               product_name: 'Bobinas de aço', goods_invoice_numbers: %w[1001 1002],
               freight_cents: 555_040, weight_freight_cents: 500_000, value_freight_cents: 30_000, ad_valorem_cents: 5_040, toll_cents: 20_000,
               other_charges_cents: nil, goods_value_cents: 11_259_672, icms_base_cents: 555_040, icms_cents: 66_605,
               raw_data: { 'id_pedagio_ctrc' => 'Cobrar + Pedágio', 'nm_emissao_vale_pedagio' => 'VPO CLIENTE - TARGET' })
      end
      let!(:manifest) { create(:atua_manifest, tenant:, number: '40798', branch_name: 'JR TRANSPORTES', issued_on: Date.new(2026, 10, 1), plate: 'EXU0F72') }
      let!(:link) do
        create(:atua_transport_document_manifest, tenant:, transport_document_code: 80_842, manifest_number: '40798', branch_name: 'JR TRANSPORTES')
      end

      scenario 'shows every detail of the transport document' do
        visit transport_documents_path
        click_on '74130'

        expect(page).to have_current_path(transport_document_path(transport_document, return_to: transport_documents_path))
        expect(page).to have_css('h1.page-title', text: 'CT-e 74130')
        expect(dl_to_hash('#document_data')).to eq(
          'Número' => '74130',
          'Tipo do documento' => 'CT-e',
          'Lançado em' => '02/10/2026',
          'Emitido em' => '01/10/2026 16:45',
          'Situação' => 'Válido',
          'Situação na SEFAZ' => 'Autorizado',
          'Tipo do serviço' => 'Normal',
          'Filial' => 'JR TRANSPORTES',
        )
        expect(dl_to_hash('#parties')).to eq(
          'Remetente' => 'USIMINAS 60.894.730/0001-05',
          'Destinatário' => 'FIAT 16.701.716/0001-56',
          'Pagador' => 'USIMINAS 60.894.730/0001-05',
          'Consignatário' => '-',
        )
        expect(dl_to_hash('#transport')).to eq(
          'Origem' => 'Ipatinga/MG',
          'Destino' => 'Betim/MG',
          'Placa' => 'EXU0F72',
          'Placa da carreta' => 'BEV4G50',
          'Motorista' => 'José Motorista',
          'Distância (km)' => '230,50',
          'Peso (kg)' => '19.170,00',
          'Produto' => 'Bobinas de aço',
          'Notas fiscais' => '1001, 1002',
        )
        expect(dl_to_hash('#values')).to eq(
          'Frete' => 'R$ 5.550,40',
          'Frete peso' => 'R$ 5.000,00',
          'Frete valor' => 'R$ 300,00',
          'Ad valorem' => 'R$ 50,40',
          'Pedágio' => 'R$ 200,00 Fora do frete',
          'Vale-pedágio pago' => 'R$ 0,00',
          'Pedágio na Atua' => 'Cobrar + Pedágio',
          'Emissão do vale pedágio' => 'VPO CLIENTE - TARGET',
          'Outras cobranças' => '-',
          'Valor da mercadoria' => 'R$ 112.596,72',
          'Base do ICMS' => 'R$ 5.550,40',
          'ICMS' => 'R$ 666,05',
        )
        expect(html_table_to_rows(table: find_by_id('transport_document_manifests'))).to eq(
          [
            ['Número', 'Emitido em', 'Placa', 'Situação'],
            ['40798', '01/10/2026', 'EXU0F72', 'Válido'],
          ],
        )
      end

      scenario 'opens the manifest of the transport document' do
        visit transport_document_path(transport_document)
        click_on '40798'

        expect(page).to have_current_path(manifest_path(manifest), ignore_query: true)
      end

      context 'when a later manifest only lists the transport document in the MDF-e report' do
        let!(:later_manifest) do
          create(:atua_manifest, tenant:, number: '41365', branch_name: 'JR TRANSPORTES', issued_on: Date.new(2026, 11, 1), plate: 'TBR2J02',
                                 status: nil)
        end

        before do
          create(:atua_manifest_document, tenant:, manifest_code: later_manifest.code, transport_document_number: '74130',
                                          transport_document_series: 1, branch_name: 'JR TRANSPORTES')
        end

        scenario 'lists the manifest that the CT-e report does not know yet' do
          visit transport_document_path(transport_document)

          expect(Atua::TransportDocumentManifest.count).to eq(1)
          expect(html_table_to_rows(table: find_by_id('transport_document_manifests'))).to eq(
            [
              ['Número', 'Emitido em', 'Placa', 'Situação'],
              ['40798', '01/10/2026', 'EXU0F72', 'Válido'],
              ['41365', '01/11/2026', 'TBR2J02', 'Válido'],
            ],
          )

          click_on '41365'

          expect(page).to have_current_path(manifest_path(later_manifest), ignore_query: true)
        end
      end

      scenario 'tells that there is no empty leg to reach the transport document' do
        visit transport_document_path(transport_document)

        expect(EmptyLeg.count).to eq(0)
        expect(page).to have_text('Sem KM vazio, porque este CT-e está na primeira viagem da placa ou o manifesto dele ainda não foi importado.')
      end

      context 'when the empty leg to reach the transport document was calculated' do
        let!(:previous_manifest) { create(:atua_manifest, tenant:, code: 41_100, number: '40700', plate: 'EXU0F72') }
        let!(:origin) do
          create(:location, lookup_key: 'RUA DAS FLORES 10|BETIM|MG', street: 'RUA DAS FLORES 10', city: 'BETIM', state: 'MG',
                            precision_type: 'address')
        end
        let!(:destination) { create(:location, lookup_key: '|IPATINGA|MG', city: 'IPATINGA', state: 'MG', precision_type: 'city') }
        let!(:empty_leg) do
          create(:empty_leg, tenant:, plate: 'EXU0F72', previous_manifest_code: 41_100, next_manifest_code: manifest.code, origin:, destination:,
                             distance_km: BigDecimal('217.44'), precision_type: 'city', calculated_at: Time.zone.local(2026, 10, 1, 18, 5))
        end

        before { create(:empty_leg_transport_document, empty_leg:, tenant:, transport_document_code: 80_842) }

        scenario 'shows the empty kilometers driven to reach the pickup' do
          visit transport_document_path(transport_document)

          expect(EmptyLegTransportDocument.count).to eq(1)
          expect(dl_to_hash("#empty_leg_#{empty_leg.id}")).to eq(
            'De' => 'RUA DAS FLORES 10 - BETIM/MG',
            'Para' => 'IPATINGA/MG',
            'KM vazio' => '217,44 km',
            'Precisão' => 'Centro da cidade',
            'Calculado em' => '01/10/2026 18:05',
          )
          expect(page).to have_no_css("#empty_leg_#{empty_leg.id}", text: '40700')
        end
      end

      context 'with access to the freight expenses' do
        let!(:freight_expenses_resource) { create(:resource, name: 'Despesas de frete', slug: 'freight_expenses', writable: false) }

        let!(:atua_expense) do
          create(:atua_expense, tenant:, history_name: 'DESCARGA - CHAPA', total_cents: 35_000, cost_object: transport_document)
        end

        context 'when the freight has a commission' do
          let!(:freight_expense) do
            create(:freight_expense, tenant:, transport_document:, base_cents: 488_435, icms_cents: 66_605, amount_cents: 9_769)
          end
          let!(:tonnage_expense) { create(:freight_expense, :tonnage, tenant:, transport_document:) }
          let!(:insurance_expense) do
            create(:freight_expense, :insurance, tenant:, transport_document:, base_cents: 1_393_502,
                                                 international_percentage: BigDecimal('0.065'), international_insurance_cents: 906,
                                                 iof_percentage: BigDecimal('7.38'), iof_cents: 67,
                                                 national_iof_percentage: BigDecimal('7.38'), national_iof_cents: 23, amount_cents: 1_303)
          end

          scenario 'shows the net freight without discounting a toll that is outside the gross freight' do
            visit transport_document_path(transport_document)

            expect(FreightExpense.count).to eq(3)
            expect(dl_to_hash('#transport_document_net_freight')).to eq(
              'Frete bruto' => 'R$ 5.550,40',
              '(−) Comissões' => 'R$ 97,69',
              '(−) Custos por tonelada' => 'R$ 408,53',
              '(−) Seguro nacional da carga' => 'R$ 3,30',
              '(−) Seguro internacional da carga (com IOF)' => 'R$ 9,73',
              '(−) Forro de lona' => 'R$ 0,00',
              '(−) Combustível' => 'R$ 0,00',
              '(−) ICMS antecipado com guia pendente' => 'R$ 0,00',
              '(−) Frete do terceiro' => 'R$ 0,00',
              '(−) Antecipação bancária' => 'R$ 0,00',
              '(−) INSS patronal do terceiro' => 'R$ 0,00',
              '(−) Despesas do frete na Atua' => 'R$ 350,00',
              '(−) Pedágio' => 'R$ 0,00',
              '(=) Frete líquido' => 'R$ 4.681,15',
            )
          end

          scenario 'lists the commission, the tonnage cost and the national and international insurance of the export cargo apart' do
            visit transport_document_path(transport_document)

            expect(transport_document.freight_expenses.count).to eq(3)
            expect(html_table_to_rows(table: find_by_id('transport_document_freight_expenses'))).to eq(
              [
                ['Tipo', 'Regra ou custo', 'Base de cálculo', 'ICMS deduzido da base', 'Taxa', 'Valor'],
                ['Comissão', 'Nacional', 'R$ 4.884,35', 'R$ 666,05', '2,00%', 'R$ 97,69'],
                ['Custo por tonelada', 'Brasiltec – Cubatão/SP (Cubatão)', '32,500 t', '-', 'R$ 12,57/t', 'R$ 408,53'],
                ['Seguro nacional', 'Alíquota de seguro de 01/01/2026 (inclui IOF de 7,38% sobre o seguro: R$ 0,23)', 'R$ 13.935,02', '-',
                 '0,022%', 'R$ 3,30'],
                ['Seguro internacional', 'Alíquota de seguro de 01/01/2026 (inclui IOF de 7,38% sobre o seguro: R$ 0,67)', 'R$ 13.935,02', '-', '0,065%',
                 'R$ 9,73'],
              ],
            )
            expect(page).to have_css('#transport_document_freight_expenses_total', text: 'Total das despesas do frete R$ 519,25')
          end
        end

        context 'when the freight has no commission' do
          scenario 'does not show the freight expenses card' do
            visit transport_document_path(transport_document)

            expect(FreightExpense.count).to eq(0)
            expect(page).to have_css('#transport_document_net_freight')
            expect(page).to have_no_css('#transport_document_freight_expenses')
          end
        end
      end

      scenario 'does not show the net freight without access to the freight expenses' do
        visit transport_document_path(transport_document)

        expect(page).to have_css('h1.page-title', text: 'CT-e 74130')
        expect(page).to have_no_css('#transport_document_net_freight')
        expect(page).to have_no_css('#transport_document_freight_expenses')
      end

      context 'with access to the expenses' do
        let!(:expenses_resource) { create(:resource, name: 'Despesas', slug: 'expenses', writable: false) }

        scenario 'tells that there are no expenses linked to the transport document' do
          visit transport_document_path(transport_document)

          expect(Atua::Expense.count).to eq(0)
          expect(page).to have_text('Nenhuma despesa vinculada a este CT-e.')
        end

        context 'when the transport document has expenses' do
          let!(:toll) do
            create(:atua_expense, tenant:, code: 590_401, posted_at: Time.zone.local(2026, 10, 2, 7), posted_on: Date.new(2026, 10, 2),
                                  history_name: 'PEDAGIO', payee_name: 'VIA 040', total_cents: 15_000, cost_object: transport_document)
          end
          let!(:unload) do
            create(:atua_expense, tenant:, code: 590_402, posted_at: Time.zone.local(2026, 10, 3, 15), posted_on: Date.new(2026, 10, 3),
                                  history_name: 'DESCARGA - CHAPA', payee_name: nil, total_cents: 35_000, cost_object: transport_document)
          end

          before do
            truck = create(:atua_vehicle, tenant:, plate: 'EXU0F72')
            create(:atua_expense, tenant:, history_name: 'PNEUS', plate: 'EXU0F72', cost_object: truck)
            create(:atua_expense, tenant:, history_name: 'REMOVIDA', cost_object: transport_document, removed_from_atua_at: Time.current)
          end

          scenario 'lists the expenses of the freight with the total' do
            visit transport_document_path(transport_document)

            expect(Atua::Expense.count).to eq(4)
            expect(html_table_to_rows(table: find_by_id('transport_document_expenses'))).to eq(
              [
                ['Histórico', 'Lançado em', 'Favorecido', 'Valor total'],
                ['DESCARGA - CHAPA', '03/10/2026', '-', 'R$ 350,00'],
                ['PEDAGIO', '02/10/2026', 'VIA 040', 'R$ 150,00'],
              ],
            )
            expect(page).to have_css('#transport_document_expenses_total', text: 'Total de despesas R$ 500,00')
          end

          scenario 'opens an expense of the freight' do
            visit transport_document_path(transport_document)
            click_on 'PEDAGIO'

            expect(page).to have_current_path(expense_path(toll))
          end
        end

        context 'when an expense is apportioned between the freight and another one' do
          let!(:other_document) { create(:atua_transport_document, tenant:, number: '74131', series: 1) }
          let!(:toll) do
            create(:atua_expense, tenant:, code: 590_401, posted_at: Time.zone.local(2026, 10, 2, 7), posted_on: Date.new(2026, 10, 2),
                                  history_name: 'PEDAGIO', payee_name: 'VIA 040', total_cents: 60_000, transport_document_codes: [1, 2])
          end

          before do
            create(:atua_expense_allocation, expense: toll, transport_document:, amount_cents: 40_000)
            create(:atua_expense_allocation, expense: toll, transport_document: other_document, amount_cents: 20_000)
          end

          scenario 'lists only the share of the freight, marked as apportioned' do
            visit transport_document_path(transport_document)

            expect(Atua::ExpenseAllocation.count).to eq(2)
            expect(html_table_to_rows(table: find_by_id('transport_document_expenses'))).to eq(
              [
                ['Histórico', 'Lançado em', 'Favorecido', 'Valor total'],
                ['PEDAGIO', '02/10/2026', 'VIA 040', 'Rateada de R$ 600,00 R$ 400,00'],
              ],
            )
            expect(page).to have_css('#transport_document_expenses_total', text: 'Total de despesas R$ 400,00')
          end
        end

        context 'when a value complement pays back the unloading of the freight' do
          let!(:freight_expenses_resource) { create(:resource, name: 'Despesas de frete', slug: 'freight_expenses', writable: false) }
          let!(:unload) do
            create(:atua_expense, tenant:, code: 590_402, posted_at: Time.zone.local(2026, 10, 3, 15), posted_on: Date.new(2026, 10, 3),
                                  history_code: 72, history_name: 'CHAPA / CARGA, DESCARGA', payee_name: 'XODO DE MINAS', total_cents: 73_600,
                                  cost_object: transport_document)
          end
          let!(:complement) do
            create(:atua_transport_document, tenant:, number: '74150', series: 1, branch_name: 'JR TRANSPORTES', taker_name: 'USIMINAS',
                                             issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT, complemented_number: '74130',
                                             complemented_transport_document: transport_document, freight_cents: 73_600,
                                             issued_at: Time.zone.local(2026, 10, 4, 9))
          end

          before do
            create(:atua_transport_document, tenant:, number: '74151', series: 1, issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT,
                                             complemented_transport_document: transport_document, freight_cents: 99_999, canceled_at: Time.current)
          end

          scenario 'credits the complement in green against the expenses without changing the gross freight' do
            visit transport_document_path(transport_document)

            expect(Atua::TransportDocument.count).to eq(3)
            expect(html_table_to_rows(table: find_by_id('transport_document_expenses'))).to eq(
              [
                ['Histórico', 'Lançado em', 'Favorecido', 'Valor total'],
                ['CHAPA / CARGA, DESCARGA', '03/10/2026', 'XODO DE MINAS', 'R$ 736,00'],
                ['Complemento de valores — CT-e 74150 Crédito de complemento', '04/10/2026', 'USIMINAS', '-R$ 736,00'],
              ],
            )
            expect(page).to have_css("#complement_credit_atua_transport_document_#{complement.id} .text-success", text: '-R$ 736,00')
            expect(page).to have_css('#transport_document_expenses_total', text: 'Total de despesas R$ 0,00')
            expect(dl_to_hash('#values')['Frete']).to eq('R$ 5.550,40')
            expect(dl_to_hash('#transport_document_net_freight')).to include(
              'Frete bruto' => 'R$ 5.550,40',
              '(−) Despesas do frete na Atua' => 'R$ 736,00',
              '(+) Complementos de valores' => 'R$ 736,00',
              '(=) Frete líquido' => 'R$ 5.550,40',
            )
          end

          scenario 'opens the complement and shows its value transferred to the original transport document' do
            visit transport_document_path(transport_document)
            within('#transport_document_expenses') { click_on '74150' }

            expect(page).to have_current_path(transport_document_path(complement), ignore_query: true)
            expect(dl_to_hash('#document_data')['CT-e complementado']).to eq('74130')
            expect(html_table_to_rows(table: find_by_id('transport_document_expenses'))).to eq(
              [
                ['Histórico', 'Lançado em', 'Favorecido', 'Valor total'],
                ['Repassado como crédito ao CT-e 74130', '04/10/2026', 'USIMINAS', 'R$ 736,00'],
              ],
            )
            expect(dl_to_hash('#transport_document_net_freight')).to include(
              'Frete bruto' => 'R$ 736,00',
              '(−) Complemento repassado ao CT-e original' => 'R$ 736,00',
              '(=) Frete líquido' => 'R$ 0,00',
            )
          end
        end
      end
    end

    context 'when transport documents carry tolls inside the freight and none at all' do
      let!(:freight_expenses_resource) { create(:resource, name: 'Despesas de frete', slug: 'freight_expenses', writable: false) }
      let!(:included) do
        create(:atua_transport_document, tenant:, number: '74140', branch_code: 2, freight_cents: 1_000_000, weight_freight_cents: 850_000, toll_cents: 30_000,
                                         icms_cents: 120_000, raw_data: { 'id_pedagio_ctrc' => 'Incluso', 'nm_emissao_vale_pedagio' => 'SEM VALE PEDÁGIO' })
      end
      let!(:toll_voucher) { create(:atua_toll_voucher, tenant:, transport_document_number: '74140', branch_code: 2, toll_cents: 30_000) }
      let!(:without_toll) do
        create(:atua_transport_document, tenant:, number: '74141', freight_cents: 300_000, weight_freight_cents: 300_000, toll_cents: 0)
      end

      scenario 'highlights the toll included in the freight and discounts its voucher from the net freight' do
        visit transport_document_path(included)

        expect(Atua::TransportDocument.count).to eq(2)
        expect(dl_to_hash('#values')).to eq(
          'Frete' => 'R$ 10.000,00',
          'Frete peso' => 'R$ 8.500,00',
          'Frete valor' => '-',
          'Ad valorem' => '-',
          'Pedágio' => 'R$ 300,00 Incluso no frete',
          'Vale-pedágio pago' => 'R$ 300,00',
          'Pedágio na Atua' => 'Incluso',
          'Emissão do vale pedágio' => 'SEM VALE PEDÁGIO',
          'Outras cobranças' => '-',
          'Valor da mercadoria' => '-',
          'Base do ICMS' => '-',
          'ICMS' => 'R$ 1.200,00',
        )
        expect(dl_to_hash('#transport_document_net_freight')).to eq(
          'Frete bruto' => 'R$ 10.000,00',
          '(−) Comissões' => 'R$ 0,00',
          '(−) Custos por tonelada' => 'R$ 0,00',
          '(−) Seguro nacional da carga' => 'R$ 0,00',
          '(−) Seguro internacional da carga (com IOF)' => 'R$ 0,00',
          '(−) Forro de lona' => 'R$ 0,00',
          '(−) Combustível' => 'R$ 0,00',
          '(−) ICMS antecipado com guia pendente' => 'R$ 0,00',
          '(−) Frete do terceiro' => 'R$ 0,00',
          '(−) Antecipação bancária' => 'R$ 0,00',
          '(−) INSS patronal do terceiro' => 'R$ 0,00',
          '(−) Despesas do frete na Atua' => 'R$ 0,00',
          '(−) Pedágio' => 'R$ 300,00',
          '(=) Frete líquido' => 'R$ 9.700,00',
        )
      end

      scenario 'marks a transport document without toll' do
        visit transport_document_path(without_toll)

        expect(dl_to_hash('#values')).to eq(
          'Frete' => 'R$ 3.000,00',
          'Frete peso' => 'R$ 3.000,00',
          'Frete valor' => '-',
          'Ad valorem' => '-',
          'Pedágio' => 'R$ 0,00 Sem pedágio',
          'Vale-pedágio pago' => 'R$ 0,00',
          'Pedágio na Atua' => '-',
          'Emissão do vale pedágio' => '-',
          'Outras cobranças' => '-',
          'Valor da mercadoria' => '-',
          'Base do ICMS' => '-',
          'ICMS' => '-',
        )
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }
    let!(:transport_document) { create(:atua_transport_document, tenant:, number: '74130') }

    before { login_as(operator, scope: :user) }

    context 'without access to the transport documents' do
      scenario 'is sent back with an access denied message' do
        visit transport_documents_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end

      scenario 'cannot open a transport document' do
        visit transport_document_path(transport_document)

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the transport documents' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'lists and opens the transport documents' do
        visit transport_documents_path

        expect(Atua::TransportDocument.count).to eq(1)
        expect(html_table_to_rows.size).to eq(2)

        click_on '74130'

        expect(page).to have_current_path(transport_document_path(transport_document, return_to: transport_documents_path))
      end

      context 'when the transport document has a manifest' do
        let!(:manifest) { create(:atua_manifest, tenant:, number: '40798', branch_name: transport_document.branch_name) }

        before do
          create(:atua_transport_document_manifest, tenant:, transport_document_code: transport_document.code, manifest_number: manifest.number,
                                                    branch_name: transport_document.branch_name)
        end

        scenario 'does not link the manifests without access to them' do
          visit transport_document_path(transport_document)

          expect(html_table_to_rows(table: find_by_id('transport_document_manifests'))).to eq(
            [
              ['Número', 'Emitido em', 'Placa', 'Situação'],
              ['40798', '01/10/2026', 'RHJ4E07', 'Válido'],
            ],
          )
          expect(page).to have_no_link('40798')
        end
      end

      context 'with the Atua import enabled for the company', flipper: { atua_import: :tenant } do
        scenario 'does not offer the resync' do
          visit transport_document_path(transport_document)

          expect(page).to have_css('h1.page-title', text: 'CT-e 74130')
          expect(page).to have_no_button('Sincronizar o dia')
        end

        scenario 'cannot resync through a forged request' do
          expect { page.driver.submit :post, resync_transport_document_path(transport_document), {} }.not_to have_enqueued_job(Atua::ImportReportJob)

          expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        end
      end

      context 'when the transport document has expenses' do
        let!(:toll) { create(:atua_expense, tenant:, history_name: 'PEDAGIO', cost_object: transport_document) }

        scenario 'does not show the expenses without access to them' do
          visit transport_document_path(transport_document)

          expect(Atua::Expense.count).to eq(1)
          expect(page).to have_no_text('Despesas do frete')
          expect(page).to have_no_text('PEDAGIO')
        end
      end
    end
  end

  context 'on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:transport_document) { create(:atua_transport_document, tenant:, number: '74130', plate: 'EXU0F72') }

    before do
      login_as(owner, scope: :user)
      use_mobile_screen
    end

    scenario 'goes back to the filtered listing' do
      visit transport_documents_path(plate: 'EXU0F72')
      click_on '74130 - EXU0F72'

      expect(page).to have_css('h1.page-title', text: 'CT-e 74130')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      find('.btn-back').click

      expect(page).to have_current_path(transport_documents_path(plate: 'EXU0F72'))
      expect(page).to have_css('h1.page-title', text: 'CT-es')
      expect(page).to have_no_css('html[aria-busy], html[data-turbo-preview]')
      expect(Atua::TransportDocument.count).to eq(1)
      expect(html_table_to_rows).to eq(
        [['NÚMERO', 'AÇÕES'],
         ['74130 - EXU0F72 Tipo do documento CT-e Lançado em 01/10/2026 Emitido em 01/10/2026 Frete bruto R$ 555,04 Motorista - Grupo de clientes - Origem - Destino -', '']],
      )
    end

    context 'when the transport document is listed' do
      let!(:freight_expenses_resource) { create(:resource, name: 'Despesas de frete', slug: 'freight_expenses', writable: false) }
      let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
      let!(:listed) do
        create(:atua_customer, tenant:, code: 7100, customer_group: usiminas)
        create(:atua_transport_document, tenant:, number: '74140', plate: 'RVR8J90', posted_on: Date.new(2026, 10, 2), freight_cents: 1_000_000,
                                         driver_code: 20, driver_name: 'MARIA SOUZA', taker_code: 7100, origin_city: 'Ipatinga',
                                         origin_state: 'MG', destination_city: 'Santos', destination_state: 'SP')
      end

      before do
        create(:driver, tenant:, code: 20, display_name: 'MARIA')
        create(:freight_expense, tenant:, transport_document: listed, amount_cents: 100_000)
      end

      scenario 'shows the plate next to the number and stacks the other columns under it without horizontal scroll' do
        visit transport_documents_path

        expect(page).to have_css('th', text: /\ANúmero\z/i)
        expect(page).to have_no_css('th', text: /\APlaca\z/i)
        expect(page).to have_no_css('th', text: /\AFrete bruto\z/i)
        expect(page).to have_no_css('th', text: /\AMotorista\z/i)
        expect(find("#atua_transport_document_#{listed.id} .table-identity a").text).to eq('74140 - RVR8J90')
        details = find("#atua_transport_document_#{listed.id} .transport-document-mobile-details")
        expect(details.all('dt').map(&:text).zip(details.all('dd').map(&:text))).to eq(
          [['Tipo do documento', 'CT-e'], ['Lançado em', '02/10/2026'], ['Emitido em', '01/10/2026'], ['Frete bruto', 'R$ 10.000,00'], ['Frete líquido', 'R$ 9.000,00'],
           ['Motorista', 'MARIA'], ['Grupo de clientes', 'USIMINAS'], ['Origem', 'Ipatinga/MG'], ['Destino', 'Santos/SP']],
        )
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    context 'when transport documents have different drivers and customer groups' do
      let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
      let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
      let!(:other_group) { create(:customer_group, tenant: other_tenant, name: 'ARCELOR') }
      let!(:inactive_group) { create(:customer_group, tenant:, name: 'CSN', activated_at: nil) }
      let!(:usiminas_customer) { create(:atua_customer, tenant:, code: 7100, customer_group: usiminas) }
      let!(:maria_trip) do
        create(:atua_transport_document, tenant:, number: '75002', plate: 'RVR8J90', driver_code: 20, driver_name: 'MARIA SOUZA', taker_code: usiminas_customer.code)
      end
      let!(:jose_trip) { create(:atua_transport_document, tenant:, number: '75001', plate: 'RVR2C34', driver_code: 10, driver_name: 'JOSE SILVA', taker_code: 7200) }
      let!(:stranger_trip) { create(:atua_transport_document, tenant: other_tenant, number: '75003', driver_code: 30, driver_name: 'PEDRO LIMA') }

      scenario 'searches the drivers and the active customer groups of the tenant and filters by them' do
        visit transport_documents_path
        find(:link, href: '#filtersModal').click

        within('#driver_code_select') do
          find('.select2-trigger').click
          expect(all('.select2-option').map(&:text)).to eq(['JOSE SILVA', 'MARIA SOUZA'])

          find('.select2-search').fill_in(with: 'mar')
          find('.select2-option', text: 'MARIA SOUZA').click
        end

        within('#customer_group_id_select') do
          find('.select2-trigger').click
          expect(all('.select2-option').map(&:text)).to eq(%w[GERDAU USIMINAS])

          find('.select2-option', text: 'USIMINAS').click
        end

        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
        click_on 'Aplicar Filtros'

        expect(page).to have_current_path(/driver_code=20&customer_group_id=\d+/)
        expect(page).to have_css("#atua_transport_document_#{maria_trip.id}")
        expect(page).to have_no_css("#atua_transport_document_#{jose_trip.id}")
        expect(page).to have_css('#driver_code_select .select2-single-value', text: 'MARIA SOUZA', visible: :all)
        expect(page).to have_css('#customer_group_id_select .select2-single-value', text: 'USIMINAS', visible: :all)
      end

      context 'when the customers belong to different groups' do
        let!(:usiminas_branch) { create(:atua_customer, tenant:, code: 7101, name: 'USIMINAS CUBATAO', document: '12.345.678/0001-90', customer_group: usiminas) }
        let!(:gerdau_customer) { create(:atua_customer, tenant:, code: 7200, name: 'GERDAU OURO BRANCO', document: '98.765.432/0001-10', customer_group: gerdau) }
        let!(:stranger_customer) { create(:atua_customer, tenant: other_tenant, code: 7300, name: 'CLIENTE DE OUTRA') }
        let!(:branch_trip) { create(:atua_transport_document, tenant:, number: '75004', taker_code: usiminas_branch.code) }

        scenario 'lists every customer of the tenant and searches them by name or digits of the document' do
          visit transport_documents_path
          find(:link, href: '#filtersModal').click

          within('#customer_code_select') do
            find('.select2-trigger').click
            options = all('.select2-option').map(&:text)
            expect(options).to include('GERDAU OURO BRANCO - 98.765.432/0001-10', 'USIMINAS CUBATAO - 12.345.678/0001-90')
            expect(options.size).to eq(tenant.atua_customers.count)
            expect(options).not_to include(a_string_matching('CLIENTE DE OUTRA'))

            find('.select2-search').fill_in(with: '12345678')
            expect(all('.select2-option').map(&:text)).to eq(['USIMINAS CUBATAO - 12.345.678/0001-90'])

            find('.select2-search').fill_in(with: 'ouro branco')
            expect(all('.select2-option').map(&:text)).to eq(['GERDAU OURO BRANCO - 98.765.432/0001-10'])
            find('.select2-option', text: 'GERDAU OURO BRANCO').click
          end

          click_on 'Aplicar Filtros'

          expect(page).to have_current_path(/customer_code=7200/)
          expect(page).to have_no_css("#atua_transport_document_#{branch_trip.id}")
        end

        scenario 'lists only the customers of the selected group and drops a customer outside of it' do
          visit transport_documents_path(customer_code: gerdau_customer.code)
          find(:link, href: '#filtersModal').click

          expect(page).to have_css('#customer_code_select .select2-single-value', text: 'GERDAU OURO BRANCO', visible: :all)

          within('#customer_group_id_select') do
            find('.select2-trigger').click
            find('.select2-option', text: 'USIMINAS').click
          end

          expect(page).to have_no_css('#customer_code_select .select2-single-value', visible: :all)

          within('#customer_code_select') do
            find('.select2-trigger').click
            options = all('.select2-option').map(&:text)
            expect(options).to include('USIMINAS CUBATAO - 12.345.678/0001-90')
            expect(options.size).to eq(usiminas.customers.count)
            expect(options).not_to include(a_string_matching('GERDAU'))
          end
        end

        scenario 'filters by the selected group and customer' do
          visit transport_documents_path(customer_group_id: usiminas.id, customer_code: usiminas_branch.code)
          find(:link, href: '#filtersModal').click

          expect(page).to have_css('#customer_code_select .select2-single-value', text: 'USIMINAS CUBATAO', visible: :all)
          expect(page).to have_css("#atua_transport_document_#{branch_trip.id}")
          expect(page).to have_no_css("#atua_transport_document_#{maria_trip.id}")
        end
      end
    end

    context 'when the transport document has expenses' do
      let!(:expenses_resource) { create(:resource, name: 'Despesas', slug: 'expenses', writable: false) }

      before do
        create(:atua_expense, tenant:, history_name: 'PEDAGIO', payee_name: 'VIA 040', total_cents: 15_000, cost_object: transport_document)
      end

      scenario 'keeps only the history and the total of the expenses without horizontal scroll' do
        visit transport_document_path(transport_document)

        expect(page).to have_css('#transport_document_expenses td', text: 'R$ 150,00')
        expect(page).to have_no_css('#transport_document_expenses th', text: 'Favorecido')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    scenario 'keeps only the essential columns without horizontal scroll' do
      visit transport_documents_path

      expect(page).to have_link('74130')
      expect(page).to have_no_css('th', text: 'Placa')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    context 'when the empty leg to reach the transport document was calculated' do
      let!(:location) do
        create(:location, lookup_key: 'AVENIDA DAS INDUSTRIAS 1500|SANTANA DE PARNAIBA|SP', street: 'AVENIDA DAS INDUSTRIAS 1500',
                          city: 'SANTANA DE PARNAIBA', state: 'SP')
      end
      let!(:empty_leg) { create(:empty_leg, tenant:, origin: location, destination: location) }

      before { create(:empty_leg_transport_document, empty_leg:, tenant:, transport_document_code: transport_document.code) }

      scenario 'stacks the empty leg details without horizontal scroll' do
        visit transport_document_path(transport_document)

        expect(page).to have_css("#empty_leg_#{empty_leg.id}", text: '48,20 km')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end
  end

  context 'on a tablet', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      login_as(owner, scope: :user)
      use_mobile_screen(width: 820, height: 1180)
    end

    scenario 'stacks the period filters one below the other' do
      visit transport_documents_path
      find(:link, href: '#filtersModal').click

      within('#filtersModal') { expect(page).to have_field('Data final') }
      start_top = page.evaluate_script("document.getElementById('start_date').getBoundingClientRect().top")
      end_top = page.evaluate_script("document.getElementById('end_date').getBoundingClientRect().top")
      expect(end_top).to be > start_top
    end

    scenario 'moves to the end date as soon as the start date is filled in' do
      visit transport_documents_path
      find(:link, href: '#filtersModal').click
      page.document.synchronize do
        raise Capybara::ExpectationNotMet unless page.evaluate_script('document.activeElement.id') == 'filtersModal'
      end

      within('#filtersModal') { fill_in 'Data inicial', with: Date.new(2026, 10, 1) }

      expect(page.evaluate_script('document.activeElement.id')).to eq('end_date')
      expect(find_field('Data final')[:min]).to eq('2026-10-01')
    end
  end
end
