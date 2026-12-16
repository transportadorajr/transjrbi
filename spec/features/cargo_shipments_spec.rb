require 'rails_helper'

describe 'Cargo shipments' do
  before do
    travel_to Time.zone.local(2026, 12, 14, 9)
    allow(Gerensat::TripEstimatesCommand).to receive(:call).and_return({})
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
                                loading_on: Date.new(2026, 12, 14), weight_tons: 35, truck_group: rodotrem, prioritized_at: Time.current)
      end
      let!(:rio_azul) do
        create(:cargo_shipment, tenant:, origin_city: paranavai, customer_name: 'RIO AZUL', destination_city: 'Rio de Janeiro',
                                destination_state: 'RJ', loading_on: Date.new(2026, 12, 14), weight_tons: 38, employee: carioca)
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
            ['Data de carregamento', 'Cliente', 'Origem', 'Destino', 'Toneladas', 'Tipo de conjunto', 'Encaminhamento', 'Situação', 'Ações'],
            ['14/12/2026', 'CONSOLATA MARIALVA', 'Maringá - PR', 'SP', '35 t', 'Rodotrem', '', 'Aberta', 'Opções Visualizar Alterar Cancelar Excluir'],
            ['14/12/2026', 'RIO AZUL', 'Paranavaí - PR', 'Rio de Janeiro - RJ', '38 t', '', 'CARIOCA', 'Encaminhada',
             'Opções Visualizar Alterar Cancelar Excluir'],
            ['14/12/2026', 'TERRAFEC', 'Maringá - PR', 'SP', '', '', '', 'Cancelada', 'Opções Visualizar Alterar Reabrir Excluir'],
            ['15/12/2026', 'COAMO', 'Maringá - PR', 'PANVIP - RJ', '', '', 'AMARAL BIGOLIN', 'Encaminhada',
             'Opções Visualizar Alterar Cancelar Excluir'],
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
            ['11/12/2026', 'REGIO', 'Maringá - PR', 'Sumaré - SP', '', '', '', 'Aberta', 'Opções Visualizar Alterar Cancelar Excluir'],
            ['14/12/2026', 'CONSOLATA MARIALVA', 'Maringá - PR', 'SP', '35 t', 'Rodotrem', '', 'Aberta', 'Opções Visualizar Alterar Cancelar Excluir'],
          ],
        )
        expect(page).to have_css('.counter-card', text: "Cargas\n3")
        expect(page).to have_css('.counter-card', text: "Abertas\n2")
      end

      scenario 'filters the shipments by customer name' do
        visit cargo_shipments_path(customer_name: 'azul')

        expect(html_table_to_rows.drop(1).map(&:second)).to eq(['RIO AZUL'])
      end

      scenario 'sorts the shipments by customer name' do
        visit cargo_shipments_path(sort: 'customer_name', direction: 'asc')

        expect(html_table_to_rows.drop(1).map(&:second)).to eq(['COAMO', 'CONSOLATA MARIALVA', 'RIO AZUL', 'TERRAFEC'])
      end

      scenario 'shows the shipment details' do
        visit cargo_shipment_path(rio_azul)

        expect(page).to have_css('h1.page-title', text: 'RIO AZUL')
        expect(dl_to_hash('#cargo_shipment_data')).to eq(
          'Cliente' => 'RIO AZUL',
          'Data de carregamento' => '14/12/2026',
          'Origem' => 'Paranavaí - PR',
          'Destino' => 'Rio de Janeiro - RJ',
          'Toneladas' => '38 t',
          'Tipo de conjunto' => '',
          'Encaminhamento' => 'CARIOCA',
          'Prioridade' => 'Não',
          'Situação' => 'Encaminhada',
          'Observações' => '',
        )
      end

      scenario 'does not show a shipment of another tenant' do
        visit cargo_shipment_path(stranger_shipment)

        expect(page.status_code).to eq(404)
      end

      scenario 'cancels a shipment from its page and reopens it' do
        visit cargo_shipment_path(coamo)
        click_on 'Cancelar carga'

        expect(page).to have_current_path(cargo_shipment_path(coamo))
        expect(page).to have_text('Carga cancelada com sucesso.')
        expect(coamo.reload).to be_canceled

        click_on 'Reabrir carga'

        expect(page).to have_text('Carga reaberta com sucesso.')
        expect(coamo.reload).not_to be_canceled
        expect(coamo.status).to eq(:forwarded)
      end

      scenario 'does not cancel a shipment that is already canceled' do
        visit cargo_shipments_path
        page.driver.submit :patch, cancel_cargo_shipment_path(terrafec), {}

        expect(page).to have_text('Esta carga já está cancelada.')
        expect(terrafec.reload).to be_canceled
      end

      scenario 'asks for confirmation before canceling and removing a shipment' do
        visit cargo_shipments_path

        expect(page).to have_css("#cargo_shipment_#{coamo.id} a[data-turbo-confirm='Tem certeza que deseja cancelar esta carga?']")
        expect(page).to have_css("#cargo_shipment_#{coamo.id} a[data-turbo-confirm='Tem certeza que deseja excluir esta carga da programação?']")
      end

      scenario 'removes a shipment' do
        visit cargo_shipments_path

        expect { page.driver.submit :delete, cargo_shipment_path(coamo), {} }.to change(CargoShipment, :count).by(-1)

        expect(page).to have_current_path(cargo_shipments_path)
        expect(page).to have_text('Carga excluída com sucesso.')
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
      scenario 'creates a prioritized shipment forwarded to a driver' do
        visit cargo_shipments_path
        click_on 'Nova Carga'

        expect(page).to have_select('Motorista', options: ['Selecione', 'JOSÉ DA SILVA (CARIOCA)'])

        fill_in 'Cliente', with: 'consolata marialva'
        fill_in 'Data de carregamento', with: '2026-12-15'
        select 'Maringá - PR', from: 'Cidade de origem'
        fill_in 'Cidade de destino', with: 'Ipatinga'
        fill_in 'UF de destino', with: 'mg'
        fill_in 'Toneladas', with: '45'
        select 'Rodotrem', from: 'Tipo de conjunto'
        check 'Carga prioritária'
        select 'JOSÉ DA SILVA (CARIOCA)', from: 'Motorista'

        expect { click_on 'Cadastrar Carga' }.to change(CargoShipment, :count).by(1)

        shipment = CargoShipment.last
        expect(page).to have_current_path(cargo_shipment_path(shipment))
        expect(page).to have_text('Carga cadastrada com sucesso.')
        expect(shipment).to have_attributes(tenant:, customer_name: 'CONSOLATA MARIALVA', loading_on: Date.new(2026, 12, 15), origin_city: maringa,
                                            destination_city: 'Ipatinga', destination_state: 'MG', weight_tons: BigDecimal('45'),
                                            truck_group: rodotrem, employee: carioca, forwarding_note: nil, prioritized?: true, status: :forwarded)
      end

      scenario 'shows the errors of the required fields' do
        visit new_cargo_shipment_path
        fill_in 'Data de carregamento', with: ''

        expect { click_on 'Cadastrar Carga' }.not_to change(CargoShipment, :count)

        expect(page).to have_text('Cliente não pode ficar em branco')
        expect(page).to have_text('Cidade de origem não pode ficar em branco')
        expect(page).to have_text('UF de destino não pode ficar em branco')
      end
    end

    context 'when editing a shipment' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'TERRAFEC') }

      scenario 'forwards the shipment to a third party' do
        visit cargo_shipment_path(shipment)
        click_on 'Alterar'
        fill_in 'Terceiro ou outro encaminhamento', with: 'AMARAL BIGOLIN'

        expect { click_on 'Salvar Alterações' }.not_to change(CargoShipment, :count)

        expect(page).to have_current_path(cargo_shipment_path(shipment))
        expect(page).to have_text('Carga atualizada com sucesso.')
        expect(shipment.reload).to have_attributes(forwarding_note: 'AMARAL BIGOLIN', employee: nil, status: :forwarded)
      end
    end
  end

  context 'when trucks are arriving in the base region' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:ls) { create(:truck_group, :ls, tenant:) }
    let!(:consolata) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA MARIALVA', truck_group: rodotrem) }
    let!(:indemil) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'INDEMIL GUAIRA', truck_group: ls) }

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
        expect(page).to have_select('Carga', options: ['Selecione', '14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP · Rodotrem'])
        select '14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP · Rodotrem', from: 'Carga'
        click_on 'Encaminhar'
      end

      expect(page).to have_text('Carga de CONSOLATA MARIALVA encaminhada com sucesso.')
      expect(consolata.reload).to have_attributes(employee: carioca, status: :forwarded)
      expect(indemil.reload.employee).to be_nil
      within('#cargo_supply') do
        expect(page).to have_text('CONSOLATA MARIALVA em 14/12/2026')
        expect(page).to have_no_link('Encaminhar carga')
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
      consolata.update!(forwarding_note: 'AMARAL BIGOLIN')

      within('#cargo_shipment_forwarding_modal') do
        select '14/12/2026 · CONSOLATA MARIALVA · São Paulo - SP · Rodotrem', from: 'Carga'
        click_on 'Encaminhar'

        expect(page).to have_text('Nenhuma carga aberta da região aceita este caminhão.')
      end
      expect(consolata.reload.employee).to be_nil
    end
  end

  context 'when the arriving truck has a Gerensat estimate' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:before_arrival) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA MARIALVA', loading_on: Date.new(2026, 12, 14)) }
    let!(:after_arrival) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'RIO AZUL', loading_on: Date.new(2026, 12, 15)) }
    let(:api_url) { 'https://gerensat.example.test/Api' }

    before do
      allow(Gerensat::TripEstimatesCommand).to receive(:call).and_call_original
      allow(Rails.application.credentials).to receive(:dig).and_call_original
      allow(Rails.application.credentials).to receive(:dig).with(:gerensat, anything) do |_scope, key|
        { username: 'api.test', password: 'secret', url: api_url }[key]
      end
      stub_request(:post, "#{api_url}/usuario/login")
        .to_return(status: 200, body: { status: true, result: { token: 'token-1', expires: '7h' }, id: 1 }.to_json)
      stub_request(:post, "#{api_url}/posicoes/ultimas").to_return(status: 200, body: {
        status: true,
        result: [{
          placa: 'RHJ-4E07', datahora: '2026-12-14 08:50:00', posicao: 'BR-376, km 180, Mandaguari - PR',
          viagem: { id: 662_019, transittime: { chegadaEstimada: '2026-12-15 08:30:00', statusLogistico: 'No prazo', distanciaRestanteMetros: 320_400 } }
        }],
      }.to_json)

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
             'faltam 320 km · BR-376, km 180, Mandaguari - PR Posição de 14/12/2026 08:50', 'Chegando', '', ''],
            ['AMARAL BIGOLIN', 'BBB2B22', '', 'Maringá - PR', '13/12/2026', 'Sem previsão', '', 'Chegando', '', ''],
          ],
        )
      end
      expect(WebMock).to have_requested(:post, "#{api_url}/posicoes/ultimas").with(body: { statusViagem: true }.to_json).once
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

      within('#cargo_supply') do
        expect(page).to have_css('th', text: 'POSIÇÃO ATUAL')
        expect(page).to have_css('td', text: 'faltam 320 km · BR-376, km 180, Mandaguari - PR')
        expect(page).to have_css('td small', text: 'Posição de 14/12/2026 08:50')
      end
    end
  end

  context 'when the Gerensat API is unavailable' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let(:api_url) { 'https://gerensat.example.test/Api' }

    before do
      allow(Gerensat::TripEstimatesCommand).to receive(:call).and_call_original
      allow(Rails.application.credentials).to receive(:dig).and_call_original
      allow(Rails.application.credentials).to receive(:dig).with(:gerensat, anything) do |_scope, key|
        { username: 'api.test', password: 'secret', url: api_url }[key]
      end
      stub_request(:post, "#{api_url}/usuario/login").to_timeout
      allow(Rails.error).to receive(:report).and_call_original

      maringa.update!(base: true)
      carioca.update!(driver: create(:driver, tenant:, code: 501))
      manifest = create(:atua_manifest, tenant:, plate: 'RHJ4E07', trip_started_at: Time.zone.local(2026, 12, 12, 8), closed_at: nil)
      document = create(:atua_transport_document, tenant:, driver_code: 501, axles: 9)
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                      destination_city: 'Maringá', destination_state: 'PR')
      login_as(owner, scope: :user)
    end

    scenario 'opens the screen without the estimated arrival' do
      visit cargo_shipments_path

      expect(page).to have_css('h1.page-title', text: 'Programação de embarques')
      expect(Atua::Manifest.count).to eq(1)
      within('#cargo_supply') do
        expect(html_table_to_rows(table: find('table')).last.values_at(0, 5)).to eq(['CARIOCA', 'Sem previsão'])
      end
      expect(Rails.error).to have_received(:report).with(an_instance_of(Gerensat::RequestError)).at_least(:once)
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

      scenario 'lists the shipments without the management actions' do
        visit cargo_shipments_path

        expect(CargoShipment.count).to eq(1)
        expect(html_table_to_rows.last).to eq(['14/12/2026', 'TERRAFEC', 'Maringá - PR', 'São Paulo - SP', '', '', '', 'Aberta', ''])
        expect(page).to have_no_link('Nova Carga')
      end

      scenario 'cannot forward a shipment through a forged request' do
        page.driver.submit :post, forward_cargo_shipments_path,
                           { cargo_shipment_forwarding: { employee_id: carioca.id, cargo_shipment_id: shipment.id } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(shipment.reload.employee).to be_nil
      end

      scenario 'cannot cancel a shipment through a forged request' do
        page.driver.submit :patch, cancel_cargo_shipment_path(shipment), {}

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(shipment.reload).not_to be_canceled
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'CONSOLATA MARIALVA') }

    before { login_as(owner, scope: :user) }

    scenario 'keeps the essential columns and collapses the actions into a menu' do
      visit cargo_shipments_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'CLIENTE')
      expect(page).to have_css('th', text: 'DESTINO')
      expect(page).to have_no_css('th', text: 'ORIGEM')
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
