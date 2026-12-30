require 'rails_helper'

describe 'Third party return' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Retorno dos terceiros', slug: 'third_party_return', writable: false) }
  let(:december) { { start_date: '2026-12-01', end_date: '2026-12-31' } }

  before { travel_to Time.zone.local(2026, 12, 17, 10) }

  context 'without a signed in user' do
    scenario 'redirects to the login screen' do
      visit third_party_return_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }

    before { login_as(operator, scope: :user) }

    context 'without access to the third party return' do
      scenario 'is sent back with an access denied message' do
        visit third_party_return_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the third party return' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'opens the screen from the intelligence menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Inteligência'
          click_on 'Retorno dos terceiros'
        end

        expect(page).to have_current_path(third_party_return_path)
        expect(page).to have_css('h1', exact_text: 'Retorno dos terceiros')
        expect(page).to have_text('CT-es emitidos de 01/12/2026 a 31/12/2026')
        expect(page).to have_text('Cadastre as placas da frota própria para separar os caminhões terceiros.')
        expect(page).to have_text('Nenhum registro encontrado', count: 2)
      end
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }
    let!(:transport_documents_resource) { create(:resource, name: 'CT-es', slug: 'transport_documents', writable: false) }
    let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
    let!(:alameda) { create(:customer_group, tenant:, name: 'ALAMEDA') }
    let!(:first_contract) { create_document(number: '76196', plate: 'MAM5101', freight_cents: 378_388, paid_cents: 276_933, driver_name: 'JOAO TERCEIRO') }

    def create_document(number:, plate:, freight_cents:, paid_cents: nil, taker_code: 6678, issued_at: Time.zone.local(2026, 12, 3, 9), **attributes)
      create(:atua_transport_document, tenant:, number:, plate:, freight_cents:, taker_code:, issued_at:, **attributes).tap do |document|
        create(:freight_expense, :third_party_freight, tenant:, transport_document: document, amount_cents: paid_cents) if paid_cents
      end
    end

    before do
      login_as(owner, scope: :user)
      create(:own_fleet, tenant:, plates: %w[NLP6A36])
      create(:atua_customer, tenant:, code: 6678, customer_group: gerdau)
      create(:atua_customer, tenant:, code: 477, customer_group: alameda)
      create_document(number: '76197', plate: 'MAM5101', freight_cents: 154_490, paid_cents: 113_067, driver_name: 'JOAO TERCEIRO')
      pending_guide = create_document(number: '76390', plate: 'BOO1099', freight_cents: 439_932, paid_cents: 315_748, driver_name: 'PAULO AGREGADO',
                                      issued_at: Time.zone.local(2026, 12, 10, 9))
      create(:freight_expense, :advance_icms, tenant:, transport_document: pending_guide, amount_cents: 59_000)
      create(:atua_expense_allocation, expense: create(:atua_expense, tenant:, history_code: 503, total_cents: 45_407), transport_document: first_contract)
      create(:freight_expense, :employer_inss, tenant:, transport_document: first_contract, amount_cents: 11_077)
      create(:freight_expense, :anticipation, tenant:, transport_document: first_contract, amount_cents: 4_919)
      create_document(number: '76391', plate: 'BOO1099', freight_cents: 159_395, driver_name: 'PAULO AGREGADO', issued_at: Time.zone.local(2026, 12, 10, 9))
      create_document(number: '76011', plate: 'NLP6A36', freight_cents: 563_713, paid_cents: 100_000, driver_name: 'MOTORISTA DA FROTA')
      create_document(number: '76091', plate: 'RHL2G11', freight_cents: 2_177_112, taker_code: 477)
      create_document(number: '75900', plate: 'BOO1099', freight_cents: 300_000, paid_cents: 200_000, driver_name: 'PAULO AGREGADO',
                      issued_at: Time.zone.local(2026, 11, 20, 9))
      create(:atua_transport_document, tenant: other_tenant, number: '76555', plate: 'XYZ1A23', freight_cents: 999_999, taker_code: 6678)
    end

    scenario 'shows what Gerdau paid, what the third parties got and what was left for the company in the month' do
      visit third_party_return_path

      expect(Atua::TransportDocument.where(tenant:).count).to eq(7)
      expect(all('.counter-card').map { |card| card.text.squish }).to eq(
        ['Frete cobrado R$ 11.322,05', 'Pago aos terceiros R$ 7.057,48', 'Guias de ICMS R$ 1.044,07', 'INSS patronal R$ 110,77',
         'Custo financeiro R$ 49,19', 'Retorno da JR R$ 3.060,54', 'Margem 27,0%'],
      )
      expect(find_by_id('third_party_return_icms_notice')).to have_text('incluem R$ 590,00 de guias ainda não lançadas na Atua')
      expect(find_by_id('third_party_return_icms_notice')).to have_text('CT-e sem guia: 76390.')
      expect(page).to have_text('1 CT-e ainda não tem o frete do terceiro informado no contrato de frete, então o retorno dele está maior do que o real.')
      expect(html_table_to_rows(table: find('#third_party_return_vehicles table'))).to eq(
        [
          ['Placa', 'CT-es', 'Frete cobrado', 'Pago ao terceiro', 'ICMS', 'INSS', 'Financeiro', 'Retorno da JR', 'Margem'],
          ['BOO1099 PAULO AGREGADO', '2', 'R$ 5.993,27', 'R$ 3.157,48', 'R$ 590,00', 'R$ 0,00', 'R$ 0,00', 'R$ 2.245,79', '37,5%'],
          ['MAM5101 JOAO TERCEIRO', '2', 'R$ 5.328,78', 'R$ 3.900,00', 'R$ 454,07', 'R$ 110,77', 'R$ 49,19', 'R$ 814,75', '15,3%'],
        ],
      )
      expect(html_table_to_rows(table: find('#third_party_return_documents table'))).to eq(
        [
          ['CT-e', 'Emissão', 'Placa', 'Frete cobrado', 'Pago ao terceiro', 'ICMS', 'INSS', 'Financeiro', 'Retorno da JR'],
          ['76391 PAULO AGREGADO', '10/12/2026', 'BOO1099', 'R$ 1.593,95', 'R$ 0,00 Sem frete do terceiro', 'R$ 0,00', 'R$ 0,00', 'R$ 0,00', 'R$ 1.593,95'],
          ['76390 PAULO AGREGADO Sem guia de ICMS', '10/12/2026', 'BOO1099', 'R$ 4.399,32', 'R$ 3.157,48', 'R$ 590,00', 'R$ 0,00', 'R$ 0,00', 'R$ 651,84'],
          ['76197 JOAO TERCEIRO', '03/12/2026', 'MAM5101', 'R$ 1.544,90', 'R$ 1.130,67', 'R$ 0,00', 'R$ 0,00', 'R$ 0,00', 'R$ 414,23'],
          ['76196 JOAO TERCEIRO', '03/12/2026', 'MAM5101', 'R$ 3.783,88', 'R$ 2.769,33', 'R$ 454,07', 'R$ 110,77', 'R$ 49,19', 'R$ 400,52'],
        ],
      )
      expect(page).to have_no_text('NLP6A36')
      expect(page).to have_no_text('RHL2G11')
      expect(page).to have_no_text('XYZ1A23')

      click_on '76196'

      expect(page).to have_current_path(transport_document_path(first_contract), ignore_query: true)
    end

    scenario 'opens the CT-e without a guide from the ICMS notice' do
      visit third_party_return_path

      within('#third_party_return_icms_notice') { click_on '76390' }

      expect(page).to have_current_path(transport_document_path(Atua::TransportDocument.find_by!(tenant:, number: '76390')), ignore_query: true)
    end

    context 'with more than one CT-e without a guide' do
      before do
        document = create_document(number: '76420', plate: 'MAM5101', freight_cents: 200_000, paid_cents: 150_000, driver_name: 'JOAO TERCEIRO',
                                   issued_at: Time.zone.local(2026, 12, 15, 9))
        create(:freight_expense, :advance_icms, tenant:, transport_document: document, amount_cents: 21_476)
      end

      scenario 'names all of them in the notice and marks only them in the shipments' do
        visit third_party_return_path

        expect(Atua::TransportDocument.where(tenant:).count).to eq(8)
        expect(find_by_id('third_party_return_icms_notice').text.squish).to eq(
          'As guias de ICMS incluem R$ 804,76 de guias ainda não lançadas na Atua, calculadas pelo ICMS do CT-e. CT-es sem guia: 76420, 76390.',
        )
        expect(html_table_to_rows(table: find('#third_party_return_documents table')).drop(1).map(&:first)).to eq(
          ['76420 JOAO TERCEIRO Sem guia de ICMS', '76391 PAULO AGREGADO', '76390 PAULO AGREGADO Sem guia de ICMS', '76197 JOAO TERCEIRO',
           '76196 JOAO TERCEIRO'],
        )
      end
    end

    context 'when a user without access to the CT-es opens the screen' do
      let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }

      before do
        create(:access, user: operator, resource:, reads: true)
        login_as(operator, scope: :user)
      end

      scenario 'names the CT-e without a guide without linking to it' do
        visit third_party_return_path

        expect(find_by_id('third_party_return_icms_notice')).to have_text('CT-e sem guia: 76390.')
        expect(find_by_id('third_party_return_icms_notice')).to have_no_link
      end
    end

    context 'with a Gerdau load of an own truck missing from the own fleet list' do
      before do
        create_document(number: '76510', plate: 'APN7H75', freight_cents: 895_327, driver_name: 'MARCOS DA FROTA', vehicle_ownership: 'Próprio',
                        issued_at: Time.zone.local(2026, 12, 15, 9))
        Atua::TransportDocument.where(tenant:, number: '76391').update_all(vehicle_ownership: 'Agregado')
      end

      scenario 'does not list it as third party nor warn about its missing third party freight' do
        visit third_party_return_path

        expect(Atua::TransportDocument.where(tenant:).count).to eq(8)
        expect(html_table_to_rows(table: find('#third_party_return_vehicles table')).drop(1).map(&:first))
          .to eq(['BOO1099 PAULO AGREGADO', 'MAM5101 JOAO TERCEIRO'])
        expect(page).to have_text('1 CT-e ainda não tem o frete do terceiro informado no contrato de frete, então o retorno dele está maior do que o real.')
        expect(page).to have_no_text('APN7H75')
        expect(page).to have_no_text('76510')
      end
    end

    scenario 'sorts the plates by what the third party got' do
      visit third_party_return_path

      within('#third_party_return_vehicles thead') { click_on 'Pago ao terceiro' }

      expect(Atua::TransportDocument.where(tenant:).count).to eq(7)
      expect(html_table_to_rows(table: find('#third_party_return_vehicles table')).drop(1).map(&:first))
        .to eq(['MAM5101 JOAO TERCEIRO', 'BOO1099 PAULO AGREGADO'])
    end

    scenario 'sorts the plates by the ICMS guides' do
      visit third_party_return_path

      within('#third_party_return_vehicles thead') { click_on 'ICMS' }

      expect(Atua::TransportDocument.where(tenant:).count).to eq(7)
      expect(html_table_to_rows(table: find('#third_party_return_vehicles table')).drop(1).map(&:first))
        .to eq(['BOO1099 PAULO AGREGADO', 'MAM5101 JOAO TERCEIRO'])
    end

    scenario 'filters another period through the filters modal' do
      visit third_party_return_path

      within('#filtersModal') do
        fill_in 'Emitidos a partir de', with: '2026-11-01'
        fill_in 'Emitidos até', with: '2026-11-30'
        click_on 'Aplicar Filtros'
      end

      expect(page).to have_text('CT-es emitidos de 01/11/2026 a 30/11/2026')
      expect(Atua::TransportDocument.where(tenant:).count).to eq(7)
      expect(page).to have_no_css('#third_party_return_notice')
      expect(page).to have_no_css('#third_party_return_icms_notice')
      expect(html_table_to_rows(table: find('#third_party_return_vehicles table')).drop(1))
        .to eq([['BOO1099 PAULO AGREGADO', '1', 'R$ 3.000,00', 'R$ 2.000,00', 'R$ 0,00', 'R$ 0,00', 'R$ 0,00', 'R$ 1.000,00', '33,3%']])
    end

    scenario 'sends back to the screen when the end date precedes the start date' do
      visit third_party_return_path(start_date: '2026-12-10', end_date: '2026-12-01')

      expect(page).to have_current_path(third_party_return_path)
      expect(page).to have_text('Emitidos até não pode ser anterior à data inicial')
    end

    scenario 'exports the plates and the shipments to their own sheets', :xlsx_service do
      visit third_party_return_path(december.merge(format: :xlsx))

      expect(downloaded_xlsx_sheet_names).to eq(['Retorno por placa', 'Embarques'])
      expect(downloaded_xlsx_records(0)).to eq(
        [{ 'Placa' => 'BOO1099', 'Motoristas' => 'PAULO AGREGADO', 'CT-es' => 2, 'Frete cobrado' => 5993.27, 'Pago ao terceiro' => 3157.48,
           'ICMS' => 590.0, 'INSS' => 0.0, 'Financeiro' => 0.0, 'Retorno da JR' => 2245.79, 'Margem' => 0.375 },
         { 'Placa' => 'MAM5101', 'Motoristas' => 'JOAO TERCEIRO', 'CT-es' => 2, 'Frete cobrado' => 5328.78, 'Pago ao terceiro' => 3900.0,
           'ICMS' => 454.07, 'INSS' => 110.77, 'Financeiro' => 49.19, 'Retorno da JR' => 814.75, 'Margem' => 0.153 }],
      )
      expect(downloaded_xlsx_records(1).map { |record| record.values_at('CT-e', 'Placa', 'ICMS', 'INSS', 'Financeiro', 'Retorno da JR') })
        .to eq([['76391', 'BOO1099', 0.0, 0.0, 0.0, 1593.95], ['76390', 'BOO1099', 590.0, 0.0, 0.0, 651.84],
                ['76197', 'MAM5101', 0.0, 0.0, 0.0, 414.23], ['76196', 'MAM5101', 454.07, 110.77, 49.19, 400.52]])
    end

    scenario 'fits the screen on a phone', :js do
      use_mobile_screen(width: 360)
      visit third_party_return_path

      expect(page).to have_css('#third_party_return_vehicles td', text: 'BOO1099')
      expect(page).to have_css('#third_party_return_documents td', text: '76391')
      expect(page).to have_css('#third_party_return_documents .badge', text: 'Sem guia de ICMS')
      expect(page).to have_css('.counter-card', text: /INSS patronal/i)
      expect(page).to have_no_css('#third_party_return_vehicles th', text: /INSS/i)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'keeps the return visible in both tables on a small desktop, with the costs only on a wide one', :js do
      use_mobile_screen(width: 1280)
      visit third_party_return_path

      expect(page).to have_css('#third_party_return_vehicles th', text: /Retorno da JR/i)
      expect(page).to have_no_css('#third_party_return_vehicles th', text: /INSS/i)
      expect(table_overflows).to all(be(false))

      use_mobile_screen(width: 1440)

      expect(page).to have_css('#third_party_return_vehicles th', text: /INSS/i)
      expect(page).to have_css('#third_party_return_documents th', text: /INSS/i)
      expect(table_overflows).to all(be(false))
    end

    scenario 'sorts by a cost whose column is hidden through the sort menu, from the highest', :js do
      use_mobile_screen(width: 1280)
      visit third_party_return_path

      within('#third_party_return_vehicles') do
        click_on 'Ordenar por'
        click_on 'INSS'
      end

      expect(page).to have_current_path(third_party_return_path(sort: 'employer_inss', direction: 'desc'))
      expect(page).to have_css('#third_party_return_vehicles tbody tr:first-child', text: 'MAM5101')

      use_mobile_screen(width: 1440)

      expect(page).to have_no_text('Ordenar por')
    end

    def table_overflows
      page.evaluate_script("Array.from(document.querySelectorAll('.table-responsive')).map((table) => table.scrollWidth > table.clientWidth)")
    end
  end
end
