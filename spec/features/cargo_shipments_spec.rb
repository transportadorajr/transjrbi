require 'rails_helper'

describe 'Cargo shipments' do
  before do
    travel_to Time.zone.local(2026, 12, 14, 9)
  end

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Programação de embarques', slug: 'cargo_shipments') }
  let!(:north) { create(:macro_region, tenant:, name: 'NORTE DO PARANÁ', state: 'PR', city_names: ['Maringá']) }
  let!(:northwest) { create(:macro_region, tenant:, name: 'NOROESTE DO PARANÁ', state: 'PR', city_names: ['Paranavaí']) }
  let(:maringa) { tenant.cities.find_by!(name: 'Maringá') }
  let(:paranavai) { tenant.cities.find_by!(name: 'Paranavaí') }
  let!(:rodotrem) { create(:truck_group, tenant:) }
  let!(:driver_position) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
  let!(:carioca) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', job_position: driver_position) }
  let!(:mechanic) do
    create(:employee, tenant:, name: 'MARCOS MECÂNICO', legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'mechanic'))
  end

  context 'without a signed in user' do
    scenario 'redirects the listing to the login screen' do
      visit cargo_shipments_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    def choose_customer(name)
      within('#cargo_shipment_customer_select') do
        find('.select2-trigger').click
        find('.select2-option', text: name).click
      end
    end

    context 'when there are no shipments' do
      scenario 'shows the empty state message' do
        visit cargo_shipments_path

        expect(CargoShipment.count).to eq(0)
        within('#cargo_shipments_listing') do
          expect(page).to have_text('Nenhum registro encontrado')
          expect(page).to have_no_table
        end
      end
    end

    context 'when there are shipments' do
      let!(:consolata) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA MARIALVA', destination_city: nil, destination_state: 'SP',
                                loading_on: Date.new(2026, 12, 14), weight_tons: 35, prioritized_at: Time.current,
                                delivery_on: Date.new(2026, 12, 16), delivery_time: '07:00', axles: [5, 6], body_type: %w[low_side])
      end
      let!(:rio_azul_customer) do
        create(:atua_customer, tenant:, code: 7201, name: 'RIO AZUL', document: '12.345.678/0001-90', document_digits: '12345678000190')
      end
      let!(:rio_azul) do
        create(:cargo_shipment, tenant:, origin_city: paranavai, customer: rio_azul_customer, customer_name: 'RIO AZUL',
                                destination_city: 'Rio de Janeiro', destination_state: 'RJ', loading_on: Date.new(2026, 12, 14),
                                delivery_on: Date.new(2026, 12, 17), weight_tons: 38, employee: carioca, plate: 'RHJ4E07', axles: [6])
      end
      let!(:terrafec) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'TERRAFEC', destination_city: nil, destination_state: 'SP',
                                loading_on: Date.new(2026, 12, 14), canceled_at: Time.current)
      end
      let!(:coamo) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'COAMO', destination_city: 'PANVIP', destination_state: 'RJ',
                                loading_on: Date.new(2026, 12, 15), forwarding_note: 'AMARAL BIGOLIN')
      end
      let!(:loaded) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'REGIO', destination_city: 'Sumaré', destination_state: 'SP',
                                loading_on: Date.new(2026, 12, 11))
      end
      let!(:stranger_shipment) do
        create(:cargo_shipment, tenant: other_tenant, customer_name: 'CARGA DE OUTRA', origin_city: create(:city, tenant: other_tenant))
      end

      scenario 'lists the shipments loading from today on from the logistics menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Logística'
          click_on 'Programação de embarques'
        end

        expect(page).to have_current_path(cargo_shipments_path)
        expect(CargoShipment.count).to eq(6)
        expect(html_table_to_rows).to eq(
          [
            ['Data de carregamento', 'Entrega', 'Cliente tomador', 'Remetente', 'Destinatário', 'Toneladas',
             'Encaminhamento', 'Situação', 'Ações'],
            ['14/12/2026', '16/12/2026 07h00', 'CONSOLATA MARIALVA', 'Maringá - PR', 'SP', '35 t 5 ou 6 eixos · Grade baixa', '',
             'Aberta', 'Opções Visualizar Alterar Encaminhar carga Cancelar'],
            ['14/12/2026', '17/12/2026', 'RIO AZUL', 'Paranavaí - PR', 'Rio de Janeiro - RJ', '38 t 6 eixos', 'CARIOCA · RHJ4E07', 'Encaminhada',
             'Opções Visualizar Alterar Encaminhar carga Cancelar'],
            ['14/12/2026', '', 'TERRAFEC', 'Maringá - PR', 'SP', '', '', 'Cancelada', 'Opções Visualizar Alterar Reabrir'],
            ['15/12/2026', '', 'COAMO', 'Maringá - PR', 'PANVIP - RJ', '', 'AMARAL BIGOLIN', 'Encaminhada',
             'Opções Visualizar Alterar Encaminhar carga Cancelar'],
          ],
        )
        expect(page).to have_css("#cargo_shipment_#{consolata.id}.table-warning")
        expect(page).to have_no_css("#cargo_shipment_#{rio_azul.id}.table-warning")
        expect(page).to have_css('.counter-card', text: "Cargas\n4")
        expect(page).to have_css('.counter-card', text: "Abertas\n1")
        expect(page).to have_css('.counter-card', text: "Encaminhadas\n2")
        expect(page).to have_css('.counter-card', text: "Canceladas\n1")
        expect(page).to have_link('Nova Carga', href: new_cargo_shipment_path)
        expect(page).to have_no_text('CARGA DE OUTRA')
      end

      scenario 'filters the shipments by period, origin region and status' do
        visit cargo_shipments_path
        fill_in 'Carregamento de', with: '2026-12-11'
        fill_in 'Carregamento até', with: '2026-12-14'
        select 'NORTE DO PARANÁ', from: 'Região de origem'
        select 'Aberta', from: 'Situação'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows.drop(1)).to eq(
          [
            ['11/12/2026', '', 'REGIO', 'Maringá - PR', 'Sumaré - SP', '', '', 'Aberta', 'Opções Visualizar Alterar Encaminhar carga Cancelar'],
            ['14/12/2026', '16/12/2026 07h00', 'CONSOLATA MARIALVA', 'Maringá - PR', 'SP', '35 t 5 ou 6 eixos · Grade baixa', '',
             'Aberta', 'Opções Visualizar Alterar Encaminhar carga Cancelar'],
          ],
        )
        expect(page).to have_css('.counter-card', text: "Cargas\n3")
        expect(page).to have_css('.counter-card', text: "Abertas\n2")
      end

      scenario 'filters the shipments by customer name' do
        visit cargo_shipments_path(customer_name: 'azul')

        expect(html_table_to_rows.drop(1).map(&:third)).to eq(['RIO AZUL'])
      end

      scenario 'sorts the shipments by customer name' do
        visit cargo_shipments_path(sort: 'customer_name', direction: 'asc')

        expect(html_table_to_rows.drop(1).map(&:third)).to eq(['COAMO', 'CONSOLATA MARIALVA', 'RIO AZUL', 'TERRAFEC'])
      end

      scenario 'shows the shipment details' do
        visit cargo_shipment_path(rio_azul)

        expect(page).to have_css('h1.page-title', text: 'RIO AZUL')
        expect(dl_to_hash('#cargo_shipment_data')).to eq(
          'Cliente tomador' => 'RIO AZUL',
          'CNPJ do cliente' => '12.345.678/0001-90',
          'Número do pedido' => '-',
          'Data de carregamento' => '14/12/2026',
          'Entrega' => '17/12/2026',
          'Remetente' => '-',
          'Origem' => 'Paranavaí - PR',
          'Destinatário' => '-',
          'Destino' => 'Rio de Janeiro - RJ',
          'Contato na descarga' => '-',
          'Toneladas' => '38 t',
          'Eixos' => '6 eixos',
          'Carroceria' => '-',
          'Prioridade' => 'Não',
          'Observações' => '-',
          'Quem fechou a carga' => '-',
          'Responsável pela carga' => '-',
          'Encaminhamento' => 'CARIOCA · RHJ4E07',
          'Situação' => 'Encaminhada',
          'Cadastrada por' => '14/12/2026 09:00',
        )
      end

      scenario 'does not show a shipment of another tenant' do
        visit cargo_shipment_path(stranger_shipment)

        expect(page.status_code).to eq(404)
      end

      scenario 'cancels a shipment from its page with the reason and reopens it', :js do
        visit cargo_shipment_path(coamo)
        click_on 'Cancelar carga'

        within('#cargo_shipment_cancellation_modal') do
          expect(page).to have_text('Informe o motivo do cancelamento da carga de COAMO.')
          select 'Outro motivo', from: 'Motivo'
          click_on 'Confirmar cancelamento'
          expect(page).to have_text('não pode ficar em branco')
          expect(coamo.reload).not_to be_canceled

          fill_in 'Detalhes do motivo', with: 'Pedido duplicado'
          click_on 'Confirmar cancelamento'
        end

        expect(page).to have_text('Carga cancelada com sucesso.')
        expect(page).to have_current_path(cargo_shipment_path(coamo))
        expect(dl_to_hash('#cargo_shipment_data')).to include('SITUAÇÃO' => 'Cancelada', 'MOTIVO DO CANCELAMENTO' => 'Outro motivo: Pedido duplicado')
        expect(coamo.reload).to be_canceled
        expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'other', change_reason_note: 'Pedido duplicado')

        click_on 'Reabrir carga'

        expect(page).to have_text('Carga reaberta com sucesso.')
        expect(page).to have_no_css('dt', text: 'MOTIVO DO CANCELAMENTO')
        expect(coamo.reload.status).to eq(:forwarded)
      end

      scenario 'cancels a shipment from the listing, which then shows the reason', :js do
        visit cargo_shipments_path
        within("#cargo_shipment_#{coamo.id}") { click_on 'Cancelar' }
        within('#cargo_shipment_cancellation_modal') do
          select 'Falta de veículo da JR', from: 'Motivo'
          click_on 'Confirmar cancelamento'
        end

        expect(page).to have_text('Carga cancelada com sucesso.')
        visit cargo_shipments_path

        expect(CargoShipment.count).to eq(6)
        expect(html_table_to_rows.last).to eq(['15/12/2026', '', 'COAMO', 'Maringá - PR', 'PANVIP - RJ', '', 'AMARAL BIGOLIN',
                                               'Cancelada Falta de veículo da JR', ''])
        expect(coamo.reload).to be_canceled
        expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'no_vehicle', change_reason_note: nil)
      end

      scenario 'opens the reason instead of canceling when the request brings none' do
        page.driver.submit :patch, cancel_cargo_shipment_path(coamo), {}

        expect(page.status_code).to eq(422)
        expect(page.body).to include('turbo-stream action="update" target="remote-container"', 'cargo_shipment_cancellation_modal')
        expect(coamo.reload).not_to be_canceled
      end

      scenario 'does not open the cancellation of a shipment of another tenant' do
        visit cancellation_cargo_shipment_path(stranger_shipment)

        expect(page.status_code).to eq(404)
      end

      scenario 'does not cancel a shipment that is already canceled' do
        visit cargo_shipments_path
        page.driver.submit :patch, cancel_cargo_shipment_path(terrafec), {}

        expect(page).to have_text('Esta carga já está cancelada.')
        expect(terrafec.reload).to be_canceled
      end

      scenario 'asks for the reason before canceling a shipment and does not offer to remove it' do
        visit cargo_shipments_path

        expect(page).to have_css("#cargo_shipment_#{coamo.id} a[data-turbo-stream][href='#{cancellation_cargo_shipment_path(coamo)}']")
        expect(page).to have_no_css("#cargo_shipment_#{coamo.id} a[data-turbo-method='delete']")
        expect { page.driver.submit :delete, cargo_shipment_path(coamo), {} }.not_to change(CargoShipment, :count)
        expect(page.status_code).to eq(404)
      end

      scenario 'exports the listing to PDF' do
        visit cargo_shipments_path(format: :pdf)

        text = PDF::Inspector::Text.analyze(page.body).strings.join
        expect(text).to include('Relatório da Programação de embarques')
        expect(text).to include('CONSOLATA MARIALVA')
        expect(text).to include('AMARAL BIGOLIN')
        expect(text).not_to include('REGIO')
      end
    end

    context 'when creating a shipment' do
      let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
      let!(:main_group) { create(:customer_group, tenant:, name: 'GERDAU', in_cargo_shipments_at: Time.current) }
      let!(:other_group) { create(:customer_group, tenant:, name: 'INDEMIL') }
      let!(:gerdau) do
        create(:atua_customer, tenant:, code: 7301, name: 'GERDAU ACOS LTDA', document: '45.678.901/0001-23', document_digits: '45678901000123',
                               customer_group: main_group)
      end
      let!(:other_branch) do
        create(:atua_customer, tenant:, code: 7302, name: 'GERDAU ACOS LTDA', document: '45.678.901/0002-04', document_digits: '45678901000204',
                               customer_group: main_group)
      end
      let!(:indemil) { create(:atua_customer, tenant:, code: 7303, name: 'INDEMIL', customer_group: other_group) }
      let!(:office) { create(:job_position, tenant:, name: 'ANALISTA', area_type: 'administrative') }
      let!(:negotiator) { create(:employee, tenant:, name: 'JONAS COMERCIAL', legal_id: nil, job_position: office) }
      let!(:operator) { create(:employee, tenant:, name: 'DANIEL OPERADOR', legal_id: nil, job_position: office) }

      scenario 'creates a shipment without driver or plate and calculates the freight per ton', :js do
        visit cargo_shipments_path
        click_on 'Nova Carga'

        expect(page).to have_no_text('Terceiro ou outro encaminhamento')
        within('#cargo_shipment_customer_select') do
          find('.select2-trigger').click
          expect(all('.select2-option').map(&:text)).to eq(['GERDAU ACOS LTDA - 45.678.901/0001-23', 'GERDAU ACOS LTDA - 45.678.901/0002-04'])
          find('.select2-search').fill_in(with: '45678901000204')
          find('.select2-option', text: '45.678.901/0002-04').click
        end
        fill_in 'Data de carregamento', with: Date.new(2026, 12, 15)
        fill_in 'Data de entrega', with: Date.new(2026, 12, 17)
        find_field('Horário de entrega').execute_script("this.value = '07:00'")
        select 'Maringá - PR', from: 'Cidade de origem'
        fill_in 'UF de destino', with: 'mg'
        fill_in 'Toneladas', with: '30'
        within('#cargo_shipment_axles_select') do
          find('.select2-trigger').click
          find('.select2-option', text: '5 eixos').click
          find('.select2-option', text: '6 eixos').click
        end
        find_by_id('cargo_shipment_axles_select_label').click
        within('#cargo_shipment_body_type_select') do
          find('.select2-trigger').click
          find('.select2-option', text: 'Grade baixa').click
        end
        check 'Carga prioritária'
        expect(page).to have_no_field('Valor por tonelada')
        select 'Por tonelada (R$/t)', from: 'Modalidade do frete'
        fill_in 'Valor por tonelada', with: '100,00'
        expect(page).to have_field('Valor total do frete', with: '3.000,00', readonly: true)
        fill_in 'Remetente', with: 'USINA MARINGÁ'
        fill_in 'Destinatário', with: 'CONSTRUTORA MINAS'
        fill_in 'Nome do contato na descarga', with: 'Paulo'
        fill_in 'Telefone/WhatsApp do contato', with: '44999990000'
        expect(find_field('Quem fechou a carga').all('option').map(&:text)).to eq(['Selecione', 'DANIEL OPERADOR', 'JONAS COMERCIAL'])
        select 'JONAS COMERCIAL', from: 'Quem fechou a carga'
        select 'DANIEL OPERADOR', from: 'Responsável pela carga'

        expect do
          click_on 'Cadastrar Carga'
          expect(page).to have_text('Carga cadastrada com sucesso.')
        end.to change(CargoShipment, :count).by(1)

        shipment = CargoShipment.last
        expect(page).to have_current_path(cargo_shipment_path(shipment))
        expect(shipment).to have_attributes(
          tenant:, customer_code: 7302, customer_name: 'GERDAU ACOS LTDA', loading_on: Date.new(2026, 12, 15), delivery_on: Date.new(2026, 12, 17),
          delivery_time: '07:00', origin_city: maringa, destination_city: nil, destination_state: 'MG', weight_tons: BigDecimal('30'),
          axles: [5, 6], body_type: %w[low_side], freight_rate_type: 'per_ton', freight_rate_cents: 100_00, freight_total_cents: 300_000,
          sender_name: 'USINA MARINGÁ', recipient_name: 'CONSTRUTORA MINAS', unloading_contact_name: 'Paulo', unloading_contact_phone: '44999990000', negotiator:, operator:,
          created_by: owner, employee: nil, plate: nil, prioritized?: true, status: :open
        )
        expect(dl_to_hash('#cargo_shipment_data')).to include(
          'ENTREGA' => '17/12/2026 07h00', 'CONTATO NA DESCARGA' => 'Paulo · (44) 99999-0000', 'VALOR TOTAL DO FRETE' => 'R$ 3.000,00',
          'REMETENTE' => 'USINA MARINGÁ', 'DESTINATÁRIO' => 'CONSTRUTORA MINAS',
          'CADASTRADA POR' => a_string_starting_with('Bruna Dona em')
        )
        expect(html_table_to_rows(table: find('#cargo_shipment_history table')).last[1..2]).to eq(['Bruna Dona', 'Cadastro da carga'])
      end

      context 'when an employee is listed for the shipments' do
        before { operator.update!(in_cargo_shipments: true) }

        scenario 'offers only the listed employee as who closed and who is responsible' do
          visit new_cargo_shipment_path

          ['Quem fechou a carga', 'Responsável pela carga'].each do |field|
            expect(find_field(field).all('option').map(&:text)).to eq(['Selecione', 'DANIEL OPERADOR'])
          end
        end
      end

      scenario 'saves with the state only and offers the shipment for forwarding' do
        visit new_cargo_shipment_path
        find('input[name="cargo_shipment[customer_code]"]', visible: :hidden).set('7301')
        select 'Maringá - PR', from: 'Cidade de origem'
        fill_in 'UF de destino', with: 'SP'

        expect { click_on 'Cadastrar Carga' }.to change(CargoShipment, :count).by(1)

        expect(CargoShipment.last).to have_attributes(destination_city: nil, sender_name: nil, recipient_name: nil, delivery_time: nil, employee: nil,
                                                      plate: nil)
        visit cargo_shipment_forwardings_path
        expect(html_table_to_rows.last).to eq(['14/12/2026', '', 'GERDAU ACOS LTDA 14/12/2026 · SP', 'Maringá - PR', 'SP', '', '', ''])
      end

      scenario 'shows the errors of the required fields' do
        visit new_cargo_shipment_path
        fill_in 'Data de carregamento', with: ''

        expect { click_on 'Cadastrar Carga' }.not_to change(CargoShipment, :count)

        expect(page).to have_text('Cliente tomador não pode ficar em branco')
        expect(page).to have_text('Cidade de origem não pode ficar em branco')
        expect(page).to have_text('UF de destino não pode ficar em branco')
      end

      scenario 'does not accept a delivery date before the loading date' do
        visit new_cargo_shipment_path
        fill_in 'Data de carregamento', with: '2026-12-15'
        fill_in 'Data de entrega', with: '2026-12-14'

        expect { click_on 'Cadastrar Carga' }.not_to change(CargoShipment, :count)

        expect(page).to have_text('Data de entrega não pode ser antes da data de carregamento')
      end
    end

    context 'when editing a forwarded shipment' do
      let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
      let!(:terrafec_customer) do
        create(:atua_customer, tenant:, code: 7401, name: 'TERRAFEC', document: '56.789.012/0001-34', document_digits: '56789012000134')
      end
      let!(:shipment) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer: terrafec_customer, customer_name: 'TERRAFEC', employee: carioca,
                                plate: 'RHJ4E07', axles: [6, 9], body_type: %w[sider], weight_tons: 30, freight_rate_type: 'full',
                                freight_total_cents: 500_000)
      end

      scenario 'keeps the full freight, the driver and the plate when the weight changes and records the history' do
        visit cargo_shipment_path(shipment)
        click_on 'Alterar', exact: true

        expect(page).to have_field('cargo_shipment[customer_code]', with: '7401', type: :hidden)
        expect(all('input[name="cargo_shipment[axles][]"]', visible: :hidden).map(&:value)).to eq(%w[6 9])
        fill_in 'Toneladas', with: '35'
        select 'Solicitação do cliente', from: 'Motivo'

        expect { click_on 'Salvar Alterações' }.not_to change(CargoShipment, :count)

        expect(page).to have_text('Carga atualizada com sucesso.')
        expect(shipment.reload).to have_attributes(weight_tons: BigDecimal('35'), freight_total_cents: 500_000, employee: carioca, plate: 'RHJ4E07',
                                                   axles: [6, 9], body_type: %w[sider])
        expect(html_table_to_rows(table: find('#cargo_shipment_history table'))).to eq(
          [
            ['Data e hora', 'Usuário', 'Campo', 'De', 'Para', 'Motivo'],
            ['14/12/2026 09:00 Bruna Dona', 'Bruna Dona', 'Toneladas Solicitação do cliente', '30', '35', 'Solicitação do cliente'],
            ['14/12/2026 09:00', '', 'Cadastro da carga', '', '', ''],
          ],
        )
      end
    end

    context 'when the dates of a shipment change' do
      let!(:customer) { create(:atua_customer, tenant:, code: 7601, name: 'GERDAU', document: '56.789.012/0001-34', document_digits: '56789012000134') }
      let!(:shipment) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer:, customer_name: 'GERDAU', loading_on: Date.new(2026, 12, 14),
                                delivery_on: Date.new(2026, 12, 16))
      end

      scenario 'does not save the new date without the reason' do
        visit edit_cargo_shipment_path(shipment)
        fill_in 'Data de carregamento', with: '2026-12-15'
        expect { click_on 'Salvar Alterações' }.not_to change(CargoShipmentVersion, :count)

        expect(page).to have_text('Motivo não pode ficar em branco')
        expect(shipment.reload.loading_on).to eq(Date.new(2026, 12, 14))
      end

      context 'when there is another customer to choose' do
        let!(:unidas) { create(:atua_customer, tenant:, code: 7602, name: 'UNIDAS', document: '67.890.123/0001-45', document_digits: '67890123000145') }

        scenario 'asks for the reason when the customer changes and keeps asking after an error', :js do
          visit edit_cargo_shipment_path(shipment)
          fill_in 'Remetente', with: 'USINA MARINGÁ'
          expect(page).to have_no_css('#cargo_shipment_change_reason')

          within('#cargo_shipment_customer_select') do
            find('.select2-trigger').click
            find('.select2-option', text: 'UNIDAS').click
          end
          expect(page).to have_css('#cargo_shipment_change_reason')
          click_on 'Salvar Alterações'

          expect(page).to have_text('Motivo não pode ficar em branco')
          select 'Erro de programação', from: 'Motivo'
          expect do
            click_on 'Salvar Alterações'
            expect(page).to have_text('Carga atualizada com sucesso.')
          end.to change(CargoShipmentVersion, :count).by(1).and not_change(CargoShipment, :count)

          expect(shipment.reload).to have_attributes(customer_code: unidas.code, customer_name: 'UNIDAS', sender_name: 'USINA MARINGÁ')
          expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'scheduling_error', change_reason_note: nil)
        end
      end

      scenario 'asks for the reason on a phone and shows it in the history', :js do
        visit edit_cargo_shipment_path(shipment)
        use_mobile_screen
        expect(page).to have_no_css('#cargo_shipment_change_reason')

        page.execute_script(<<~JS)
          const input = document.querySelector('[name="cargo_shipment[delivery_on]"]');
          input.value = '2026-12-17';
          input.dispatchEvent(new Event('input', { bubbles: true }));
        JS

        select 'Solicitação do cliente', from: 'Motivo'
        fill_in 'Detalhes do motivo', with: 'Recebimento só na quinta'
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
        click_on 'Salvar Alterações'

        expect(page).to have_text('Carga atualizada com sucesso.')
        expect(CargoShipment.count).to eq(1)
        expect(shipment.reload.delivery_on).to eq(Date.new(2026, 12, 17))
        expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'customer_request', change_reason_note: 'Recebimento só na quinta')
        expect(html_table_to_rows(table: find('#cargo_shipment_history table')).second)
          .to eq(['14/12/2026 09:00 Bruna Dona', 'Data de entrega Solicitação do cliente: Recebimento só na quinta', '17/12/2026'])
      end

      context 'when the shipment was rescheduled twice and canceled' do
        before do
          shipment.update_with_reason!({ loading_on: Date.new(2026, 12, 15) }, reason_type: 'no_vehicle')
          shipment.update_with_reason!({ delivery_on: Date.new(2026, 12, 18) }, reason_type: 'customer_request')
          shipment.validate_cancel(reason_type: 'other', reason_note: 'Pedido duplicado')
        end

        scenario 'lists how many times it was rescheduled and the reason of the cancellation' do
          visit cargo_shipments_path

          expect(CargoShipment.count).to eq(1)
          expect(html_table_to_rows.drop(1)).to eq(
            [['15/12/2026 Remarcada 2x', '18/12/2026', 'GERDAU', 'Maringá - PR', 'São Paulo - SP', '', '', 'Cancelada Outro motivo',
              'Opções Visualizar Alterar Reabrir']],
          )
        end

        scenario 'shows the reason of each change in the history' do
          visit cargo_shipment_path(shipment)

          expect(html_table_to_rows(table: find('#cargo_shipment_history table')).drop(1).map { |row| [*row[3..4], row.last] }).to eq(
            [['Não', 'Sim', 'Outro motivo: Pedido duplicado'], ['16/12/2026', '18/12/2026', 'Solicitação do cliente'],
             ['14/12/2026', '15/12/2026', 'Falta de veículo da JR'], ['', '', '']],
          )
        end
      end
    end

    context 'when the customer group is classified by city' do
      let!(:group) do
        create(:customer_group, tenant:, name: 'ARCELOR', in_cargo_shipments_at: Time.current, classified_by_city_at: Time.current)
      end
      let!(:juiz_de_fora) do
        create(:atua_customer, tenant:, code: 7611, name: 'ARCELORMITTAL BRASIL S.A.', city: 'JUIZ DE FORA', state: 'MG',
                               document: '17.469.701/0034-35', document_digits: '17469701003435', customer_group: group)
      end
      let!(:sabara) do
        create(:atua_customer, tenant:, code: 7877, name: 'ARCELORMITTAL BRASIL S.A.', city: 'SABARA', state: 'MG',
                               document: '17.469.701/0032-73', document_digits: '17469701003273', customer_group: group)
      end

      {
        'desktop' => ['14/12/2026', '', 'ARCELOR - SABARA/MG', 'Maringá - PR', 'SP', '', '', 'Aberta', ''],
        'phone' => ['14/12/2026', 'ARCELOR - SABARA/MG', 'SP', 'Aberta', 'Opções'],
      }.each do |device, listed_row|
        scenario "finds the customer by its city and lists the shipment with it on a #{device}", :js do
          visit new_cargo_shipment_path
          use_mobile_screen if device == 'phone'

          within('#cargo_shipment_customer_select') do
            find('.select2-trigger').click
            expect(all('.select2-option').map(&:text)).to eq(['ARCELOR - JUIZ DE FORA/MG', 'ARCELOR - SABARA/MG'])
            find('.select2-search').fill_in(with: 'sabará')
            expect(page).to have_css('.select2-option', count: 1)
            find('.select2-option', text: 'SABARA').click
          end
          select 'Maringá - PR', from: 'Cidade de origem'
          fill_in 'UF de destino', with: 'SP'

          expect do
            click_on 'Cadastrar Carga'
            expect(page).to have_text('Carga cadastrada com sucesso.')
          end.to change(CargoShipment, :count).by(1)

          expect(CargoShipment.last).to have_attributes(customer_code: 7877, customer_name: 'ARCELOR - SABARA/MG')
          visit cargo_shipments_path
          expect(CargoShipment.count).to eq(1)
          expect(html_table_to_rows(table: find('#cargo_shipments_listing table')).drop(1)).to eq([listed_row])
        end
      end
    end

    context 'when the customers load in the city of their register' do
      let!(:group) { create(:customer_group, tenant:, name: 'INDEMIL', in_cargo_shipments_at: Time.current) }
      let!(:indemil) do
        create(:atua_customer, tenant:, code: 341, name: 'INDEMIL', city: 'PARANAVAI', state: 'PR', document: '61.887.899/0001-09',
                               document_digits: '61887899000109', customer_group: group)
      end
      let!(:virginia) do
        create(:atua_customer, tenant:, code: 342, name: 'VIRGINIA', city: 'MARINGA', state: 'PR', document: '45.678.901/0001-23',
                               document_digits: '45678901000123', customer_group: group)
      end
      let!(:document) { create(:atua_transport_document, tenant:, taker_code: 341, origin_city: 'PARANAVAI', origin_state: 'PR') }
      let!(:other_document) { create(:atua_transport_document, tenant:, taker_code: 342, origin_city: 'AGUDOS', origin_state: 'SP') }

      %w[desktop phone].each do |device|
        scenario "fills the origin city when the customer is chosen on a #{device}", :js do
          visit new_cargo_shipment_path
          use_mobile_screen if device == 'phone'

          choose_customer('INDEMIL')
          expect(page).to have_select('Cidade de origem', selected: 'Paranavaí - PR')
          choose_customer('VIRGINIA')
          expect(page).to have_select('Cidade de origem', selected: 'Selecione')
          choose_customer('INDEMIL')
          expect(page).to have_select('Cidade de origem', selected: 'Paranavaí - PR')
          fill_in 'UF de destino', with: 'SP'

          expect do
            click_on 'Cadastrar Carga'
            expect(page).to have_text('Carga cadastrada com sucesso.')
          end.to change(CargoShipment, :count).by(1)

          expect(CargoShipment.last).to have_attributes(customer_code: 341, origin_city: paranavai, destination_state: 'SP')
        end
      end

      scenario 'keeps the origin city chosen by the user when the customer changes', :js do
        visit new_cargo_shipment_path

        select 'Maringá - PR', from: 'Cidade de origem'
        choose_customer('INDEMIL')

        expect(page).to have_css('#cargo_shipment_customer_select .select2-single-value', text: 'INDEMIL')
        expect(page).to have_select('Cidade de origem', selected: 'Maringá - PR')
      end

      scenario 'keeps following the customer after the form comes back with an error', :js do
        visit new_cargo_shipment_path

        choose_customer('INDEMIL')
        expect(page).to have_select('Cidade de origem', selected: 'Paranavaí - PR')
        click_on 'Cadastrar Carga'
        expect(page).to have_text('UF de destino não pode ficar em branco')
        expect(page).to have_select('Cidade de origem', selected: 'Paranavaí - PR')
        choose_customer('VIRGINIA')

        expect(page).to have_select('Cidade de origem', selected: 'Selecione')
      end

      context 'with a customer of another tenant' do
        let!(:stranger) { create(:atua_customer, tenant: other_tenant, code: 900, city: 'PARANAVAI', state: 'PR') }

        scenario 'suggests nothing for it' do
          visit origin_city_cargo_shipments_path(cargo_shipment: { customer_code: 341 })
          expect(page).to have_select('Cidade de origem', selected: 'Paranavaí - PR')

          visit origin_city_cargo_shipments_path(cargo_shipment: { customer_code: 900 })
          expect(find_field('Cidade de origem').value).to eq('')
        end
      end

      context 'with a shipment already registered' do
        let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer: virginia) }

        scenario 'keeps the stored origin city when the customer of the shipment changes', :js do
          visit edit_cargo_shipment_path(shipment)

          choose_customer('INDEMIL')

          expect(page).to have_css('#cargo_shipment_customer_select .select2-single-value', text: 'INDEMIL')
          expect(page).to have_select('Cidade de origem', selected: 'Maringá - PR')
          expect(page).to have_no_text('Sugerida pela cidade do tomador')
        end
      end
    end

    context 'when the customer requires the order number' do
      let!(:group) do
        create(:customer_group, tenant:, name: 'INDEMIL', in_cargo_shipments_at: Time.current, requires_order_number_at: Time.current)
      end
      let!(:gerdau_group) { create(:customer_group, tenant:, name: 'GERDAU', in_cargo_shipments_at: Time.current) }
      let!(:indemil) do
        create(:atua_customer, tenant:, code: 341, name: 'INDEMIL', document: '61.887.899/0001-09', document_digits: '61887899000109',
                               customer_group: group)
      end
      let!(:gerdau) do
        create(:atua_customer, tenant:, code: 7301, name: 'GERDAU', document: '45.678.901/0001-23', document_digits: '45678901000123',
                               customer_group: gerdau_group)
      end

      scenario 'marks the number as required when the customer is chosen and saves only with it', :js do
        visit new_cargo_shipment_path
        use_mobile_screen

        expect(page).to have_no_css('[data-order-number-target="field"] abbr')
        choose_customer('INDEMIL')
        expect(page).to have_css('[data-order-number-target="field"] abbr')
        choose_customer('GERDAU')
        expect(page).to have_no_css('[data-order-number-target="field"] abbr')
        choose_customer('INDEMIL')
        select 'Maringá - PR', from: 'Cidade de origem'
        fill_in 'UF de destino', with: 'SP'
        click_on 'Cadastrar Carga'

        expect(page).to have_text('Número do pedido não pode ficar em branco')
        expect(CargoShipment.count).to eq(0)
        expect(page).to have_css('[data-order-number-target="field"] abbr')

        fill_in 'Número do pedido', with: '4500123'
        expect do
          click_on 'Cadastrar Carga'
          expect(page).to have_text('Carga cadastrada com sucesso.')
        end.to change(CargoShipment, :count).by(1)

        expect(CargoShipment.last).to have_attributes(customer_code: 341, customer_name: 'INDEMIL', order_number: '4500123')
        visit cargo_shipments_path
        expect(page).to have_css('td', text: 'Pedido 4500123')
      end

      context 'with shipments already registered' do
        let!(:old_driver) { create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'driver')) }
        let!(:old) { create(:cargo_shipment, tenant:, origin_city: maringa, customer: indemil, customer_name: 'INDEMIL') }
        let!(:numbered) { create(:cargo_shipment, tenant:, origin_city: maringa, customer: gerdau, customer_name: 'GERDAU', order_number: '9100') }

        scenario 'demands the number when an old shipment is edited and records it in the history' do
          visit edit_cargo_shipment_path(old)
          click_on 'Salvar Alterações'
          expect(page).to have_text('Número do pedido não pode ficar em branco')

          fill_in 'Número do pedido', with: '4500123'
          expect { click_on 'Salvar Alterações' }.not_to change(CargoShipment, :count)

          expect(old.reload.order_number).to eq('4500123')
          expect(dl_to_hash('#cargo_shipment_data')).to include('Número do pedido' => '4500123')
          expect(html_table_to_rows(table: find('#cargo_shipment_history table')).second[2..]).to eq(['Número do pedido', '', '4500123', ''])
        end

        scenario 'still forwards and cancels an old shipment without the number' do
          visit edit_cargo_shipment_forwarding_path(old)
          find('input[name="cargo_shipment_assignment[employee_id]"]', visible: :hidden).set(old_driver.id)
          fill_in 'Placa do cavalo', with: 'RHJ4E07'
          click_on 'Salvar encaminhamento'
          expect(old.reload).to have_attributes(status: :forwarded, order_number: nil)

          page.driver.submit :patch, cancel_cargo_shipment_path(old), { cargo_shipment_cancellation: { change_reason_type: 'no_vehicle' } }
          expect(old.reload).to be_canceled
        end

        scenario 'filters the shipments by the order number' do
          visit cargo_shipments_path
          expect(CargoShipment.count).to eq(2)

          within('#filtersModal') do
            fill_in 'Número do pedido', with: '910'
            click_on 'Aplicar'
          end

          expect(html_table_to_rows.drop(1).map(&:third)).to eq(['GERDAU Pedido 9100'])
        end
      end
    end

    context 'when filtering by who closed the shipment and by the responsible' do
      let!(:office) { create(:job_position, tenant:, name: 'ANALISTA', area_type: 'administrative') }
      let!(:jonas) { create(:employee, tenant:, name: 'JONAS COMERCIAL', legal_id: nil, job_position: office) }
      let!(:daniel) { create(:employee, tenant:, name: 'DANIEL OPERADOR', legal_id: nil, job_position: office) }
      let!(:by_jonas) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'GERDAU', negotiator: jonas) }
      let!(:of_daniel) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'USIMINAS', operator: daniel) }

      scenario 'lists only the matching shipments' do
        visit cargo_shipments_path
        expect(CargoShipment.count).to eq(2)

        within('#filtersModal') do
          select 'JONAS COMERCIAL', from: 'Quem fechou a carga'
          click_on 'Aplicar'
        end
        expect(html_table_to_rows.drop(1).map(&:third)).to eq(['GERDAU'])

        visit cargo_shipments_path(operator_id: daniel.id)
        expect(html_table_to_rows.drop(1).map(&:third)).to eq(['USIMINAS'])
      end
    end

    context 'when exporting to Excel' do
      let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
      let!(:office) { create(:job_position, tenant:, name: 'ANALISTA', area_type: 'administrative') }
      let!(:jonas) { create(:employee, tenant:, name: 'JONAS COMERCIAL', legal_id: nil, job_position: office) }
      let!(:shipment) do
        create(:cargo_shipment, tenant:, origin_city: maringa, negotiator: jonas, operator: jonas, created_by: owner, axles: [5, 6],
                                order_number: '4500123', sender_name: 'USINA MARINGÁ', body_type: %w[low_side], weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00)
      end

      scenario 'brings the new columns with the freight', :xlsx_service do
        visit cargo_shipments_path(format: :xlsx)

        expect(downloaded_xlsx_records.first).to include(
          'Número do pedido' => '4500123', 'Remetente' => 'USINA MARINGÁ', 'Quem fechou a carga' => 'JONAS COMERCIAL', 'Responsável pela carga' => 'JONAS COMERCIAL', 'Cadastrada por' => 'Bruna Dona',
          'Eixos' => '5, 6', 'Carroceria' => 'Grade baixa', 'Modalidade do frete' => 'Por tonelada (R$/t)', 'Valor total do frete' => 3000
        )
      end
    end
  end

  context 'when trucks are arriving in the base region' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:consolata) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA MARIALVA') }
    let!(:indemil) { create(:cargo_shipment, tenant:, origin_city: paranavai, customer_name: 'INDEMIL GUAIRA') }

    before do
      maringa.update!(base: true)
      carioca.update!(driver: create(:driver, tenant:, code: 501))
      manifest = create(:atua_manifest, tenant:, plate: 'RHJ4E07', trip_started_at: Time.zone.local(2026, 12, 12, 8), closed_at: nil)
      document = create(:atua_transport_document, tenant:, driver_code: 501, axles: 9)
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                      origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Maringá', destination_state: 'PR')
      login_as(owner, scope: :user)
    end

    scenario 'lists the trucks to allocate with their truck group and destination' do
      visit cargo_shipments_path

      expect(Atua::Manifest.count).to eq(1)
      expect(Employee.active_drivers.count).to eq(1)
      within('#cargo_supply') do
        expect(page).to have_text('Chegando em NORTE DO PARANÁ e disponíveis na base.')
        expect(html_table_to_rows(table: find('table'))).to eq(
          [
            ['Motorista', 'Placa', 'Tipo de conjunto', 'Destino', 'Em viagem desde', 'Previsão de chegada', 'Posição atual', 'Situação',
             'Carga encaminhada', 'Ações'],
            ['CARIOCA', 'RHJ4E07', 'Rodotrem', 'Maringá - PR', '12/12/2026', 'Sem previsão', '', 'Chegando', '', ''],
          ],
        )
        expect(page).to have_link('Encaminhar carga', href: forwarding_cargo_shipments_path(employee_id: carioca.id))
      end
      expect(page).to have_css('.counter-card', text: "Caminhões a alocar\n1")
    end

    scenario 'answers not found when the driver is not a truck to allocate' do
      page.driver.header('Accept', 'text/vnd.turbo-stream.html')
      visit forwarding_cargo_shipments_path(employee_id: mechanic.id)

      expect(page.status_code).to eq(404)
    end

    scenario 'forwards a compatible shipment to the arriving driver', :js do
      visit cargo_shipments_path

      within('#cargo_supply') { click_link 'Encaminhar carga' }

      within('#cargo_shipment_forwarding_modal') do
        expect(page).to have_text('Caminhão: CARIOCA · RHJ4E07 · Rodotrem · Maringá - PR')
        expect(page).to have_select('Carga', options: ['Selecione', '14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP'])
        select '14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP', from: 'Carga'
        expect(page).to have_field('Placa do cavalo', with: 'RHJ4E07')
        click_on 'Encaminhar'
      end

      expect(page).to have_text('Carga de CONSOLATA MARIALVA encaminhada com sucesso.')
      expect(consolata.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07', status: :forwarded)
      expect(indemil.reload.employee).to be_nil
      within('#cargo_supply') do
        expect(page).to have_text('CONSOLATA MARIALVA em 14/12/2026')
        expect(page).to have_no_link('Encaminhar carga')
      end
    end

    context 'when the shipment has a freight and a recipient' do
      let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }

      before { consolata.update!(recipient_name: 'CONSTRUTORA MINAS', weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00) }

      scenario 'shows them when choosing the shipment of the truck', :js do
        visit cargo_shipments_path
        within('#cargo_supply') { click_link 'Encaminhar carga' }

        within('#cargo_shipment_forwarding_modal') do
          expect(page).to have_select('Carga', options: ['Selecione', '14/12/2026 · CONSOLATA MARIALVA · CONSTRUTORA MINAS · São Paulo - SP · 30 t · R$ 3.000,00'])
        end
      end
    end

    scenario 'keeps the driver, the situation and the action of the trucks on a phone', :js do
      visit cargo_shipments_path
      use_mobile_screen

      within('#cargo_supply') do
        expect(page).to have_css('th', text: 'MOTORISTA')
        expect(page).to have_css('th', text: 'SITUAÇÃO')
        expect(page).to have_no_css('th', text: 'PLACA')
        expect(page).to have_no_css('th', text: 'DESTINO')
        click_link 'Encaminhar carga'
      end

      expect(page).to have_css('#cargo_shipment_forwarding_modal', text: 'Caminhão: CARIOCA · RHJ4E07 · Rodotrem · Maringá - PR')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'shows the error when the shipment is no longer available', :js do
      visit cargo_shipments_path
      within('#cargo_supply') { click_link 'Encaminhar carga' }
      expect(page).to have_select('Carga', with_options: ['14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP'])
      consolata.update!(forwarding_note: 'AMARAL BIGOLIN')

      within('#cargo_shipment_forwarding_modal') do
        select '14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP', from: 'Carga'
        click_on 'Encaminhar'

        expect(page).to have_text('Nenhuma carga aberta da região aceita este caminhão.')
      end
      expect(consolata.reload.employee).to be_nil
    end
  end

  context 'when the arriving truck has a stored Gerensat position' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:before_arrival) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA MARIALVA', loading_on: Date.new(2026, 12, 14)) }
    let!(:after_arrival) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'RIO AZUL', loading_on: Date.new(2026, 12, 15)) }
    let!(:position) do
      create(:vehicle_position, tenant:, plate: 'RHJ4E07', recorded_at: Time.zone.local(2026, 12, 14, 8, 50), address: 'BR-376, km 180, Mandaguari - PR',
                                estimated_arrival_at: Time.zone.local(2026, 12, 15, 8, 30), logistic_status: 'No prazo',
                                remaining_distance_meters: 320_400)
    end

    before do
      maringa.update!(base: true)
      carioca.update!(driver: create(:driver, tenant:, code: 501))
      manifest = create(:atua_manifest, tenant:, plate: 'RHJ4E07', trip_started_at: Time.zone.local(2026, 12, 12, 8), closed_at: nil)
      document = create(:atua_transport_document, tenant:, driver_code: 501, axles: 9)
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                      origin_city: 'Ipatinga', origin_state: 'MG', destination_city: 'Maringá', destination_state: 'PR')
      create(:atua_manifest, tenant:, plate: 'BBB2B22', trip_started_at: Time.zone.local(2026, 12, 13, 8), closed_at: nil).tap do |without_sm|
        trip_document = create(:atua_transport_document, tenant:, driver_code: 777, driver_name: 'AMARAL BIGOLIN', axles: 6)
        create(:atua_manifest_document, tenant:, manifest_code: without_sm.code, transport_document_number: trip_document.number,
                                        destination_city: 'Maringá', destination_state: 'PR')
      end
      login_as(owner, scope: :user)
    end

    scenario 'shows the estimated arrival and lists the earliest arrival first' do
      visit cargo_shipments_path

      expect(Atua::Manifest.count).to eq(2)
      within('#cargo_supply') do
        expect(html_table_to_rows(table: find('table'))).to eq(
          [
            ['Motorista', 'Placa', 'Tipo de conjunto', 'Destino', 'Em viagem desde', 'Previsão de chegada', 'Posição atual', 'Situação',
             'Carga encaminhada', 'Ações'],
            ['CARIOCA', 'RHJ4E07', 'Rodotrem', 'Maringá - PR', '12/12/2026', '15/12/2026 08:30 No prazo',
             'Mandaguari - PR · faltam 320 km Posição de 14/12/2026 08:50', 'Chegando', '', ''],
            ['AMARAL BIGOLIN', 'BBB2B22', '', 'Maringá - PR', '13/12/2026', 'Sem previsão', '', 'Chegando', '', ''],
          ],
        )
      end
      expect(VehiclePosition.count).to eq(1)
      expect(WebMock).not_to have_requested(:any, /gerensat/)
    end

    context 'when it is inside the base area' do
      before { position.update!(address: 'Prx Rua Joo Rotta, MARING - PR', reference: 'em Base Transportadora Jr, Maringa, Pr') }

      scenario 'shows that the truck is at the base' do
        visit cargo_shipments_path

        expect(Atua::Manifest.count).to eq(2)
        expect(VehiclePosition.count).to eq(1)
        within('#cargo_supply') do
          expect(html_table_to_rows(table: find('table'))[1]).to eq(
            ['CARIOCA', 'RHJ4E07', 'Rodotrem', 'Maringá - PR', '12/12/2026', '15/12/2026 08:30 No prazo',
             'Na base · Maringá - PR · faltam 320 km Posição de 14/12/2026 08:50', 'Chegando', '', ''],
          )
        end
      end
    end

    context 'when its address has no city' do
      before { position.update!(address: 'BR-376, km 180', remaining_distance_meters: nil) }

      scenario 'shows the whole address' do
        visit cargo_shipments_path

        expect(Atua::Manifest.count).to eq(2)
        expect(VehiclePosition.count).to eq(1)
        within('#cargo_supply') do
          expect(html_table_to_rows(table: find('table'))[1]).to eq(
            ['CARIOCA', 'RHJ4E07', 'Rodotrem', 'Maringá - PR', '12/12/2026', '15/12/2026 08:30 No prazo',
             'BR-376, km 180 Posição de 14/12/2026 08:50', 'Chegando', '', ''],
          )
        end
      end
    end

    scenario 'warns about the shipments loading before the estimated arrival', :js do
      visit cargo_shipments_path

      within('#cargo_supply') { click_link 'Encaminhar carga' }

      within('#cargo_shipment_forwarding_modal') do
        expect(page).to have_select('Carga', options: ['Selecione', '14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP · antes da chegada',
                                                       '15/12/2026 · RIO AZUL · São Paulo - SP'])
      end
    end

    scenario 'keeps the estimated arrival visible on a phone', :js do
      visit cargo_shipments_path
      use_mobile_screen

      within('#cargo_supply') do
        expect(page).to have_css('th', text: 'PREVISÃO DE CHEGADA')
        expect(page).to have_no_css('th', text: 'POSIÇÃO ATUAL')
        expect(page).to have_text('15/12/2026 08:30')
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'shows the current position with its time on a medium screen', :js do
      visit cargo_shipments_path
      use_mobile_screen(width: 1024, height: 768)

      expect(VehiclePosition.count).to eq(1)
      within('#cargo_supply') do
        expect(page).to have_css('th', text: 'POSIÇÃO ATUAL')
        expect(page).to have_css('td', text: 'Mandaguari - PR · faltam 320 km')
        expect(page).to have_css('td span[title="BR-376, km 180, Mandaguari - PR"]', text: 'Mandaguari - PR')
        expect(page).to have_css('td small', text: 'Posição de 14/12/2026 08:50')
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'TERRAFEC') }

    before { login_as(operator, scope: :user) }

    context 'without access to the shipments' do
      scenario 'is sent back with an access denied message' do
        visit cargo_shipments_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the shipments' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'is denied the suggestion of the origin city' do
        visit origin_city_cargo_shipments_path(cargo_shipment: { customer_code: 341 })

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(page).to have_no_select('Cidade de origem')
      end

      scenario 'lists the shipments without the management actions' do
        visit cargo_shipments_path

        expect(CargoShipment.count).to eq(1)
        expect(html_table_to_rows.last).to eq(['14/12/2026', '', 'TERRAFEC', 'Maringá - PR', 'São Paulo - SP', '', '', 'Aberta', ''])
        expect(page).to have_no_link('Nova Carga')
      end

      scenario 'cannot forward a shipment through a forged request' do
        page.driver.submit :post, forward_cargo_shipments_path,
                           { cargo_shipment_forwarding: { employee_id: carioca.id, cargo_shipment_id: shipment.id } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(shipment.reload.employee).to be_nil
      end

      scenario 'cannot open or save the forwarding of a shipment' do
        visit cargo_shipment_forwardings_path
        expect(page).to have_text('TERRAFEC')
        expect(page).to have_no_link('Encaminhar carga')

        page.driver.submit :patch, cargo_shipment_forwarding_path(shipment), { cargo_shipment_assignment: { employee_id: carioca.id, plate: 'RHJ4E07' } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(shipment.reload.employee).to be_nil
      end

      scenario 'cannot open the cancellation of a shipment' do
        visit cargo_shipment_path(shipment)
        expect(page).to have_css('h1.page-title', text: 'TERRAFEC')
        expect(page).to have_no_link('Cancelar carga')

        visit cancellation_cargo_shipment_path(shipment)

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end

      scenario 'cannot cancel a shipment through a forged request' do
        page.driver.submit :patch, cancel_cargo_shipment_path(shipment), {}

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(shipment.reload).not_to be_canceled
      end
    end

    context 'with write access to the shipments but not to the freight' do
      let!(:access) { create(:access, user: operator, resource:, reads: true, creates: true) }
      let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
      let!(:customer) { create(:atua_customer, tenant:, code: 7501, document: '56.789.012/0001-34', document_digits: '56789012000134') }
      let!(:priced) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer:, weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00)
      end

      scenario 'does not see the freight in the listing, in its PDF nor in the forwarding' do
        visit cargo_shipments_path

        expect(CargoShipment.count).to eq(2)
        expect(html_table_to_rows).to eq(
          [
            ['Data de carregamento', 'Entrega', 'Cliente tomador', 'Remetente', 'Destinatário', 'Toneladas', 'Encaminhamento', 'Situação', 'Ações'],
            ['14/12/2026', '', 'TERRAFEC', 'Maringá - PR', 'São Paulo - SP', '', '', 'Aberta', 'Opções Visualizar Alterar Encaminhar carga Cancelar'],
            ['14/12/2026', '', 'CONSOLATA MARIALVA', 'Maringá - PR', 'São Paulo - SP', '30 t', '', 'Aberta',
             'Opções Visualizar Alterar Encaminhar carga Cancelar'],
          ],
        )

        visit cargo_shipment_forwardings_path
        expect(html_table_to_rows).to eq(
          [
            ['Data de carregamento', 'Entrega', 'Cliente tomador', 'Remetente', 'Destinatário', 'Toneladas', 'Ações'],
            ['14/12/2026', '', 'TERRAFEC 14/12/2026 · São Paulo - SP', 'Maringá - PR', 'São Paulo - SP', '', ''],
            ['14/12/2026', '', 'CONSOLATA MARIALVA 14/12/2026 · São Paulo - SP', 'Maringá - PR', 'São Paulo - SP', '30 t', ''],
          ],
        )

        visit edit_cargo_shipment_forwarding_path(priced)
        expect(dl_to_hash('#cargo_shipment_data').keys).not_to include('Modalidade do frete', 'Valor por tonelada', 'Valor total do frete')

        visit cargo_shipments_path(format: :pdf)
        expect(PDF::Inspector::Text.analyze(page.body).strings.join).not_to match(/Valor do frete|3\.000,00/)
      end

      scenario 'recalculates the freight from the weight without ever seeing the values' do
        visit edit_cargo_shipment_path(priced)
        expect(page).to have_field('Toneladas', with: '30')
        expect(page).to have_no_css('#cargo_shipment_freight')
        fill_in 'Toneladas', with: '40'
        expect(page.html).not_to include('100,00', 'freight_rate')
        select 'Solicitação do cliente', from: 'Motivo'
        click_on 'Salvar Alterações'

        expect(page).to have_text('Carga atualizada com sucesso.')
        expect(priced.reload.freight_total_cents).to eq(400_000)
        expect(page).to have_no_text('Valor total do frete')
        expect(page).to have_no_text('4.000,00')
        within('#cargo_shipment_history') { expect(page).to have_text('Toneladas') }
      end

      scenario 'cannot change the freight through a forged request' do
        page.driver.submit :patch, cargo_shipment_path(priced),
                           { cargo_shipment: { weight_tons: '30', freight_rate_type: 'full', freight_total: '1,00' } }

        expect(priced.reload).to have_attributes(freight_rate_type: 'per_ton', freight_rate_cents: 100_00, freight_total_cents: 300_000)
      end

      scenario 'exports the shipments to Excel without the freight', :xlsx_service do
        visit cargo_shipments_path(format: :xlsx)

        expect(downloaded_xlsx_rows.first).to include('Cliente tomador', 'Placa do cavalo', 'Placa da carreta')
        expect(downloaded_xlsx_rows.first).not_to include('Modalidade do frete', 'Valor por tonelada', 'Valor total do frete')
      end
    end

    context 'with write access to the shipments and to the freight' do
      let!(:access) { create(:access, user: operator, resource:, reads: true, creates: true) }
      let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
      let!(:freight_access) { create(:access, user: operator, resource: freight, reads: true, creates: true) }
      let!(:customer) { create(:atua_customer, tenant:, code: 7502, document: '67.890.123/0001-45', document_digits: '67890123000145') }
      let!(:priced) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer:, weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00)
      end

      context 'with a shipment priced per ton that has no weight yet' do
        let!(:unweighted) do
          create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'UNIDAS', loading_on: Date.new(2026, 12, 15), sender_name: 'USINA MARINGÁ',
                                  recipient_name: 'CONSTRUTORA MINAS', freight_rate_type: 'per_ton', freight_rate_cents: 90_00)
        end

        scenario 'sees the freight, the sender and the recipient in the listing and in its PDF' do
          visit cargo_shipments_path

          expect(CargoShipment.count).to eq(3)
          expect(html_table_to_rows).to eq(
            [
              ['Data de carregamento', 'Entrega', 'Cliente tomador', 'Remetente', 'Destinatário', 'Toneladas', 'Valor do frete',
               'Encaminhamento', 'Situação', 'Ações'],
              ['14/12/2026', '', 'TERRAFEC', 'Maringá - PR', 'São Paulo - SP', '', '', '', 'Aberta',
               'Opções Visualizar Alterar Encaminhar carga Cancelar'],
              ['14/12/2026', '', 'CONSOLATA MARIALVA Frete: R$ 3.000,00', 'Maringá - PR', 'São Paulo - SP', '30 t', 'R$ 3.000,00', '', 'Aberta',
               'Opções Visualizar Alterar Encaminhar carga Cancelar'],
              ['15/12/2026', '', 'UNIDAS Frete: R$ 90,00 por t', 'USINA MARINGÁ Maringá - PR', 'CONSTRUTORA MINAS São Paulo - SP', '',
               'R$ 90,00 por t', '', 'Aberta', 'Opções Visualizar Alterar Encaminhar carga Cancelar'],
            ],
          )

          visit cargo_shipments_path(format: :pdf)
          text = PDF::Inspector::Text.analyze(page.body).strings.join.tr("\u00A0", ' ')
          expect(text).to include('3.000,00', 'USINA', 'CONSTRUTORA')
        end
      end

      scenario 'sees and edits the freight values' do
        visit cargo_shipment_path(priced)
        expect(dl_to_hash('#cargo_shipment_data')).to include('Valor por tonelada' => 'R$ 100,00', 'Valor total do frete' => 'R$ 3.000,00')

        visit edit_cargo_shipment_path(priced)
        select 'Frete cheio (R$)', from: 'Modalidade do frete'
        fill_in 'Valor total do frete', with: '5.000,00'
        select 'Solicitação da diretoria', from: 'Motivo'
        expect { click_on 'Salvar Alterações' }.not_to change(CargoShipment, :count)

        expect(page).to have_text('Carga atualizada com sucesso.')
        expect(priced.reload).to have_attributes(freight_rate_type: 'full', freight_rate_cents: nil, freight_total_cents: 500_000)
        expect(dl_to_hash('#cargo_shipment_data')).to include('Valor por tonelada' => '-', 'Valor total do frete' => 'R$ 5.000,00')
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
    let!(:shipment) do
      create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA MARIALVA', freight_rate_type: 'full', freight_total_cents: 300_000)
    end

    before { login_as(owner, scope: :user) }

    scenario 'keeps the essential columns and collapses the actions into a menu' do
      visit cargo_shipments_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'CLIENTE TOMADOR')
      expect(page).to have_css('th', text: 'DESTINATÁRIO')
      expect(page).to have_no_css('th', text: 'REMETENTE')
      expect(page).to have_no_css('th', text: 'VALOR DO FRETE')
      expect(page).to have_text('Frete: R$ 3.000,00')
      expect(page).to have_no_css('th', text: 'ENCAMINHAMENTO')

      within("#cargo_shipment_#{shipment.id}") do
        click_button 'Opções'
        click_on 'Alterar'
      end

      expect(page).to have_current_path(edit_cargo_shipment_path(shipment))
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
