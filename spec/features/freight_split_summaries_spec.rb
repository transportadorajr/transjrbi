require 'rails_helper'

describe 'Freight split summary' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Rateio de exportação', slug: 'freight_split_summary') }

  def documents_rows
    html_table_to_rows(table: find('#freight_split_summary_documents table'))
  end

  def customers_rows
    html_table_to_rows(table: find('#freight_split_month_customers table'))
  end

  def unsplit_rows
    html_table_to_rows(table: find('#freight_split_month_documents table'))
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen' do
      visit freight_split_summary_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'without split CT-es' do
      scenario 'shows zeroed counters and the empty state' do
        visit freight_split_summary_path

        expect(FreightSplit.count).to eq(0)
        expect(page).to have_css('.counter-card', text: "Documentos\n0")
        expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 0,00")
        expect(page).to have_no_table
        expect(page).to have_text('Nenhum registro encontrado')
      end

      scenario 'leaves the export split as the only export billing screen' do
        visit root_path
        within('.sidebar-desktop') { click_on 'Exportações' }

        expect(page).to have_css('.sidebar-desktop .nav-link', exact_text: 'Rateio')
        expect(page).to have_no_css('.sidebar-desktop a[href="/export_billing"]')

        visit '/export_billing'

        expect(page.status_code).to eq(404)
      end
    end

    context 'with split CT-es' do
      let!(:october_document) do
        create(:atua_transport_document, tenant:, number: '75139', plate: 'RTB4F49', driver_name: 'JOSE DA SILVA', freight_cents: 3_300_000,
                                         issued_at: Time.zone.local(2026, 10, 5, 9))
      end
      let!(:late_october_document) do
        create(:atua_transport_document, tenant:, number: '75200', plate: 'SHX1A23', driver_name: 'PEDRO SOUZA', freight_cents: 3_000_000,
                                         issued_at: Time.zone.local(2026, 10, 31, 23, 30))
      end
      let!(:november_document) do
        create(:atua_transport_document, tenant:, number: '75310', plate: 'RTB4F49', driver_name: 'JOSE DA SILVA', freight_cents: 2_500_000,
                                         issued_at: Time.zone.local(2026, 11, 3, 8))
      end

      before do
        create(:freight_split, tenant:, transport_document: october_document, weight_tons: BigDecimal('30'), fleet_amount_cents: 1_500_000,
                               international_amount_cents: 1_800_000)
        create(:freight_split, tenant:, transport_document: late_october_document, weight_tons: BigDecimal('28.5'),
                               fleet_amount_cents: 1_425_000, international_amount_cents: 1_575_000)
        create(:freight_split, tenant:, transport_document: november_document, weight_tons: BigDecimal('25'), fleet_amount_cents: 1_250_000,
                               international_amount_cents: 1_250_000)
        create(:freight_split, tenant: other_tenant, transport_document: create(:atua_transport_document, tenant: other_tenant, number: '99999'))
      end

      scenario 'opens on the current month from the exports menu' do
        travel_to Time.zone.local(2026, 11, 20, 10)
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Exportações'
          click_on 'Rateio'
        end

        expect(page).to have_current_path(freight_split_summary_path)
        expect(FreightSplit.count).to eq(4)
        expect(page).to have_no_css('#freight_split_summary_months')
        expect(page).to have_css('.counter-card', text: "Documentos\n1")
        expect(page).to have_css('.counter-card', text: "Peso\n25,000 t")
        expect(page).to have_css('.counter-card', text: "Total da frota\nR$ 12.500,00")
        expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 12.500,00")
        expect(page).to have_css('.table-card-title', text: 'CT-es rateados, CT-es e CEs da Arcelor de 11/2026')
        expect(documents_rows).to eq(
          [
            ['Número', 'Emitido em', 'Placa', 'Motorista', 'Peso', 'Frete', 'Frota', 'Exportação'],
            ['CT-e 75310', '03/11/2026', 'RTB4F49', 'JOSE DA SILVA', '25,000 t', 'R$ 25.000,00', 'R$ 12.500,00', 'R$ 12.500,00'],
            ['Total', '', '', '', '25,000 t', 'R$ 25.000,00', 'R$ 12.500,00', 'R$ 12.500,00'],
          ],
        )
        expect(page).to have_no_text('99999')
      end

      scenario 'filters the totals and the CT-es by the issue month' do
        travel_to Time.zone.local(2026, 11, 20, 10)
        visit freight_split_summary_path

        within('#filtersModal') do
          fill_in 'Mês de emissão', with: '2026-10'
          click_on 'Aplicar Filtros'
        end

        expect(page).to have_current_path(/month=2026-10/)
        expect(FreightSplit.count).to eq(4)
        expect(page).to have_css('.counter-card', text: "Documentos\n2")
        expect(page).to have_css('.counter-card', text: "Peso\n58,500 t")
        expect(page).to have_css('.counter-card', text: "Total da frota\nR$ 29.250,00")
        expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 33.750,00")
        expect(documents_rows).to eq(
          [
            ['Número', 'Emitido em', 'Placa', 'Motorista', 'Peso', 'Frete', 'Frota', 'Exportação'],
            ['CT-e 75200', '31/10/2026', 'SHX1A23', 'PEDRO SOUZA', '28,500 t', 'R$ 30.000,00', 'R$ 14.250,00', 'R$ 15.750,00'],
            ['CT-e 75139', '05/10/2026', 'RTB4F49', 'JOSE DA SILVA', '30,000 t', 'R$ 33.000,00', 'R$ 15.000,00', 'R$ 18.000,00'],
            ['Total', '', '', '', '58,500 t', 'R$ 63.000,00', 'R$ 29.250,00', 'R$ 33.750,00'],
          ],
        )
        expect(page).to have_link('Clientes de 10/2026', href: freight_split_summary_month_path('2026-10'))
      end

      scenario 'sorts the split CT-es of the month by the export share and by the driver on the server' do
        visit freight_split_summary_path(month: '2026-10')

        within('#freight_split_summary_documents table') { click_on 'Exportação' }

        expect(page).to have_current_path(freight_split_summary_path(month: '2026-10', sort: :international, direction: :desc))
        expect(documents_rows.drop(1).map { |row| [row.first, row.last] }).to eq(
          [['CT-e 75139', 'R$ 18.000,00'], ['CT-e 75200', 'R$ 15.750,00'], ['Total', 'R$ 33.750,00']],
        )

        within('#freight_split_summary_documents table') { click_on 'Motorista' }

        expect(page).to have_current_path(freight_split_summary_path(month: '2026-10', sort: :driver_name, direction: :asc))
        expect(documents_rows.drop(1).pluck(3)).to eq(['JOSE DA SILVA', 'PEDRO SOUZA', ''])
      end

      scenario 'falls back to the current month when the month is not valid' do
        travel_to Time.zone.local(2026, 11, 20, 10)
        visit freight_split_summary_path(month: 'abc')

        expect(FreightSplit.count).to eq(4)
        expect(page).to have_css('.counter-card', text: "Documentos\n1")
        expect(documents_rows).to eq(
          [
            ['Número', 'Emitido em', 'Placa', 'Motorista', 'Peso', 'Frete', 'Frota', 'Exportação'],
            ['CT-e 75310', '03/11/2026', 'RTB4F49', 'JOSE DA SILVA', '25,000 t', 'R$ 25.000,00', 'R$ 12.500,00', 'R$ 12.500,00'],
            ['Total', '', '', '', '25,000 t', 'R$ 25.000,00', 'R$ 12.500,00', 'R$ 12.500,00'],
          ],
        )
      end
    end
  end

  context 'when the owner opens the export split with CEs of Arcelor' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let(:arcelor_ce) do
      { document_kind: 'ce', plate: 'INT6R00', driver_name: 'JECI FERREIRA', taker_name: 'ARCELORMITTAL BRASIL S.A.',
        origin_city: 'FOZ DO IGUACU', origin_state: 'PR' }
    end

    before do
      split_document = create(:atua_transport_document, tenant:, number: '75139', plate: 'RTB4F49', driver_name: 'JOSE DA SILVA',
                                                        freight_cents: 3_300_000, issued_at: Time.zone.local(2026, 11, 5, 9))
      create(:freight_split, tenant:, transport_document: split_document, weight_tons: BigDecimal('30'), fleet_amount_cents: 1_500_000,
                             international_amount_cents: 1_800_000)
      create(:atua_transport_document, tenant:, **arcelor_ce, number: '4521', freight_cents: 2_000_000, weight_tons: BigDecimal('32.5'),
                                       issued_at: Time.zone.local(2026, 11, 20, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, number: '4410', freight_cents: 1_500_000, weight_tons: BigDecimal('31'),
                                       issued_at: Time.zone.local(2026, 10, 28, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, number: '4522', freight_cents: 900_000, canceled_at: Time.zone.local(2026, 11, 21),
                                       issued_at: Time.zone.local(2026, 11, 21, 9))
      create(:atua_transport_document, tenant:, number: '75400', taker_name: 'ARCELORMITTAL BRASIL S.A.', freight_cents: 1_200_000,
                                       issued_at: Time.zone.local(2026, 11, 19, 9))
      create(:atua_transport_document, tenant:, number: '75401', plate: 'RTB4F49', driver_name: 'JOSE DA SILVA', cargo_destination_type: 'export',
                                       taker_name: 'ARCELORMITTAL BRASIL S.A.', destination_city: 'FOZ DO IGUACU', destination_state: 'PR',
                                       freight_cents: 2_500_000, weight_tons: BigDecimal('32.5'), issued_at: Time.zone.local(2026, 11, 19, 10))
      create(:atua_transport_document, tenant: other_tenant, **arcelor_ce, number: '4999', freight_cents: 700_000,
                                       issued_at: Time.zone.local(2026, 11, 20, 9))
      login_as(owner, scope: :user)
    end

    scenario 'adds the CEs of Arcelor to the export share and the national leg CT-es of Arcelor to the fleet share' do
      visit freight_split_summary_path(month: '2026-11')

      expect(Atua::TransportDocument.count).to eq(7)
      expect(page).to have_css('.counter-card', text: "Documentos\n3")
      expect(page).to have_css('.counter-card', text: "Peso\n62,500 t")
      expect(page).to have_css('.counter-card', text: "Total da frota\nR$ 40.000,00")
      expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 38.000,00")
      expect(documents_rows).to eq(
        [
          ['Número', 'Emitido em', 'Placa', 'Motorista', 'Peso', 'Frete', 'Frota', 'Exportação'],
          ['CE 4521', '20/11/2026', 'INT6R00', 'JECI FERREIRA', '32,500 t', 'R$ 20.000,00', 'R$ 0,00', 'R$ 20.000,00'],
          ['CT-e 75401', '19/11/2026', 'RTB4F49', 'JOSE DA SILVA', '0,000 t', 'R$ 25.000,00', 'R$ 25.000,00', 'R$ 0,00'],
          ['CT-e 75139', '05/11/2026', 'RTB4F49', 'JOSE DA SILVA', '30,000 t', 'R$ 33.000,00', 'R$ 15.000,00', 'R$ 18.000,00'],
          ['Total', '', '', '', '62,500 t', 'R$ 78.000,00', 'R$ 40.000,00', 'R$ 38.000,00'],
        ],
      )
    end

    scenario 'shows the CEs of Arcelor of another month apart' do
      visit freight_split_summary_path(month: '2026-10', sort: :international, direction: :desc)

      expect(Atua::TransportDocument.count).to eq(7)
      expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 15.000,00")
      expect(documents_rows).to eq(
        [
          ['Número', 'Emitido em', 'Placa', 'Motorista', 'Peso', 'Frete', 'Frota', 'Exportação'],
          ['CE 4410', '28/10/2026', 'INT6R00', 'JECI FERREIRA', '31,000 t', 'R$ 15.000,00', 'R$ 0,00', 'R$ 15.000,00'],
          ['Total', '', '', '', '31,000 t', 'R$ 15.000,00', 'R$ 0,00', 'R$ 15.000,00'],
        ],
      )
    end

    scenario 'counts the CEs of Arcelor as exported in the customers of the month' do
      visit freight_split_summary_month_path('2026-11')

      expect(Atua::TransportDocument.count).to eq(7)
      expect(customers_rows).to eq(
        [
          ['Cliente', 'Rateados', 'Sem rateio', 'Frete rateado', 'Frete sem rateio', 'Frete total', 'Rateio'],
          ['ARCELORMITTAL BRASIL S.A.', '1', '0', 'R$ 20.000,00', 'R$ 0,00', 'R$ 20.000,00', 'Com rateio'],
          ['Total', '1', '0', 'R$ 20.000,00', 'R$ 0,00', 'R$ 20.000,00', ''],
        ],
      )
      expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 20.000,00")
      expect(page).to have_text('Nenhum registro encontrado')
    end
  end

  context 'when the owner compares the customers with the previous month' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let(:arcelor_ce) { { document_kind: 'ce', plate: 'INT6R00', taker_name: 'ARCELORMITTAL BRASIL S.A.' } }

    def comparison_charts
      expect(page).to have_css('.chart-card canvas', count: 2)

      page.evaluate_script(
        'Object.values(Chartkick.charts).map((chart) => [chart.element.closest("[id$=_comparison]").id, chart.getChartObject().data.labels, ' \
        'chart.getChartObject().data.datasets.map((dataset) => [dataset.label, dataset.data])])',
      )
    end

    before do
      usiminas = create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS'])
      create(:atua_customer, tenant:, code: 501, customer_group: usiminas)
      october_cte = create(:atua_transport_document, tenant:, taker_code: 501, taker_name: 'USIMINAS IPATINGA', freight_cents: 3_300_000,
                                                     issued_at: Time.zone.local(2026, 10, 5, 9))
      create(:freight_split, tenant:, transport_document: october_cte, weight_tons: BigDecimal('30'), fleet_amount_cents: 1_500_000,
                             international_amount_cents: 1_800_000)
      september_cte = create(:atua_transport_document, tenant:, taker_code: 501, taker_name: 'USIMINAS IPATINGA', freight_cents: 2_500_000,
                                                       issued_at: Time.zone.local(2026, 9, 12, 9))
      create(:freight_split, tenant:, transport_document: september_cte, weight_tons: BigDecimal('25'), fleet_amount_cents: 1_250_000,
                             international_amount_cents: 1_250_000)
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 2_000_000, weight_tons: BigDecimal('32.5'),
                                       issued_at: Time.zone.local(2026, 10, 20, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 1_500_000, weight_tons: BigDecimal('31'),
                                       issued_at: Time.zone.local(2026, 9, 20, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 900_000, weight_tons: BigDecimal('30'),
                                       issued_at: Time.zone.local(2026, 8, 20, 9))
      login_as(owner, scope: :user)
    end

    scenario 'compares the export share and the weight of each customer with the month before the filter' do
      visit freight_split_summary_path(month: '2026-10')

      expect(Atua::TransportDocument.count).to eq(5)
      expect(page).to have_css('#freight_split_summary_international_comparison .chart-card-title', text: 'Exportação por cliente')
      expect(page).to have_css('#freight_split_summary_weight_comparison .chart-card-title', text: 'Peso por cliente')
      expect(page).to have_css('.chart-card-subtitle', text: 'Por cliente, 10/2026 comparado com 09/2026', count: 2)
    end

    scenario 'compares a month with the one before it even across the year' do
      visit freight_split_summary_path(month: '2026-01')

      expect(page).to have_css('.chart-card-subtitle', text: 'Por cliente, 01/2026 comparado com 12/2025', count: 2)
      expect(page).to have_css('.chart-card', text: 'Nenhum registro encontrado', count: 2)
    end

    scenario 'draws the month in dark blue and the previous month in light blue for each customer', :js do
      visit freight_split_summary_path(month: '2026-10')

      expect(comparison_charts).to eq(
        [
          ['freight_split_summary_international_comparison', ['ARCELORMITTAL BRASIL S.A.', 'USIMINAS'],
           [['10/2026', [20_000, 18_000]], ['09/2026', [15_000, 12_500]]]],
          ['freight_split_summary_weight_comparison', ['ARCELORMITTAL BRASIL S.A.', 'USIMINAS'],
           [['10/2026', [32.5, 30]], ['09/2026', [31, 25]]]],
        ],
      )
      expect(page.evaluate_script('Object.values(Chartkick.charts)[0].getChartObject().data.datasets.map((dataset) => dataset.backgroundColor)'))
        .to eq([ChartsHelper::BRAND_BLUE, ChartsHelper::LIGHT_BLUE])
    end
  end

  context 'when the owner reads how much of each customer went to the fleet and to the export' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let(:arcelor) { { taker_code: 502, taker_name: 'ARCELORMITTAL BRASIL S.A.' } }
    let(:arcelor_ce) { { **arcelor, document_kind: 'ce', plate: 'INT6R00' } }

    def customer_shares
      all('#freight_split_summary_customers section').map do |section|
        [section.find('h2').text, *section.all('.counter-card').map { |card| [card.find('.counter-label').text, card.find('.counter-value').text] }]
      end
    end

    before do
      create(:atua_customer, tenant:, code: 501, customer_group: create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']))
      create(:atua_customer, tenant:, code: 502, customer_group: create(:customer_group, tenant:, name: 'ARCELOR', terms: ['ARCELOR']))
      usiminas_cte = create(:atua_transport_document, tenant:, taker_code: 501, taker_name: 'USIMINAS IPATINGA', freight_cents: 3_000_000,
                                                      issued_at: Time.zone.local(2026, 11, 5, 9))
      create(:freight_split, tenant:, transport_document: usiminas_cte, fleet_amount_cents: 1_500_000, international_amount_cents: 1_500_000)
      create(:atua_transport_document, tenant:, **arcelor, cargo_destination_type: 'export', freight_cents: 4_000_000,
                                       issued_at: Time.zone.local(2026, 11, 10, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 2_000_000, issued_at: Time.zone.local(2026, 11, 12, 9))
      create(:atua_transport_document, tenant:, **arcelor_ce, freight_cents: 1_000_000, issued_at: Time.zone.local(2026, 10, 12, 9))
      create(:atua_transport_document, tenant: other_tenant, **arcelor_ce, freight_cents: 900_000, issued_at: Time.zone.local(2026, 11, 12, 9))
      login_as(owner, scope: :user)
    end

    scenario 'shows the fleet and the export shares of each customer in the filtered month' do
      visit freight_split_summary_path(month: '2026-11')

      expect(Atua::TransportDocument.count).to eq(5)
      expect(customer_shares).to eq(
        [
          ['ARCELOR', ['Frota (67%)', 'R$ 40.000,00'], ['Exportação (33%)', 'R$ 20.000,00'], ['Frete total', 'R$ 60.000,00']],
          ['USIMINAS', ['Frota (50%)', 'R$ 15.000,00'], ['Exportação (50%)', 'R$ 15.000,00'], ['Frete total', 'R$ 30.000,00']],
        ],
      )

      within('#filtersModal') do
        fill_in 'Mês de emissão', with: '2026-10'
        click_on 'Aplicar Filtros'
      end

      expect(customer_shares).to eq(
        [['ARCELOR', ['Frota (0%)', 'R$ 0,00'], ['Exportação (100%)', 'R$ 10.000,00'], ['Frete total', 'R$ 10.000,00']]],
      )
    end

    scenario 'hides the customer shares in a month without documents' do
      visit freight_split_summary_path(month: '2026-09')

      expect(Atua::TransportDocument.count).to eq(5)
      expect(page).to have_css('.page-title', text: 'Rateio de exportação')
      expect(page).to have_no_css('#freight_split_summary_customers')
    end

    scenario 'stacks the shares of each customer on a phone without scrolling sideways', :js do
      use_mobile_screen
      visit freight_split_summary_path(month: '2026-11')

      expect(Atua::TransportDocument.count).to eq(5)
      expect(page).to have_css('#freight_split_summary_customers .counter-card', count: 6)
      lefts = page.evaluate_script(
        'Array.from(document.querySelectorAll("#freight_split_summary_customers .counter-card")).map((card) => card.getBoundingClientRect().left)',
      )
      expect(lefts.uniq.size).to eq(1)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when the export split has more documents than one page' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      arcelor_ce = { document_kind: 'ce', plate: 'INT6R00', taker_name: 'ARCELORMITTAL BRASIL S.A.', weight_tons: BigDecimal('30'),
                     issued_at: Time.zone.local(2026, 11, 20, 9) }
      create_list(:atua_transport_document, 10, tenant:, freight_cents: 1_000_000, **arcelor_ce)
      create(:atua_transport_document, tenant:, number: '4401', driver_name: 'JECI FERREIRA', freight_cents: 500_000, **arcelor_ce,
                                       issued_at: Time.zone.local(2026, 11, 1, 9))
      login_as(owner, scope: :user)
    end

    scenario 'totals every document of the month on each page' do
      visit freight_split_summary_path(month: '2026-11', documents_page: 2)

      expect(Atua::TransportDocument.count).to eq(11)
      expect(documents_rows).to eq(
        [
          ['Número', 'Emitido em', 'Placa', 'Motorista', 'Peso', 'Frete', 'Frota', 'Exportação'],
          ['CE 4401', '01/11/2026', 'INT6R00', 'JECI FERREIRA', '30,000 t', 'R$ 5.000,00', 'R$ 0,00', 'R$ 5.000,00'],
          ['Total', '', '', '', '330,000 t', 'R$ 105.000,00', 'R$ 0,00', 'R$ 105.000,00'],
        ],
      )
    end
  end

  context 'when the owner opens the customers of a month' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']) }
    let(:ferrosider) do
      { payer_code: 501, taker_name: 'USIMINAS IPATINGA', origin_city: 'IPATINGA', origin_state: 'MG', recipient_name: 'FERROSIDER S/A',
        weight_tons: BigDecimal('30'), issued_at: Time.zone.local(2026, 12, 3, 8) }
    end

    before do
      create(:atua_customer, tenant:, code: 501, name: 'USIMINAS', customer_group: usiminas)
      create(:freight_split_rule, tenant:, customer_group: usiminas)
      create(:atua_transport_document, tenant:, number: '75139', freight_cents: 3_300_000, **ferrosider)
      create(:atua_transport_document, tenant:, number: '75145', freight_cents: 2_500_000, **ferrosider, recipient_name: 'ACINDAR',
                                       issued_at: Time.zone.local(2026, 12, 20, 8))
      create(:atua_transport_document, tenant:, number: '75144', freight_cents: 2_000_000, **ferrosider, taker_name: 'USIMINAS CUBATAO',
                                       origin_city: 'CUBATAO', origin_state: 'SP', issued_at: Time.zone.local(2026, 12, 10, 8))
      FreightSplits::CalculateCommand.call(tenant)
      login_as(owner, scope: :user)
    end

    scenario 'shows the customers that billed in the month, where the split applies and why the other CT-es were not split' do
      visit freight_split_summary_path(month: '2026-12')

      click_link 'Clientes de 12/2026'

      expect(page).to have_current_path(freight_split_summary_month_path('2026-12'))
      expect(page).to have_css('.page-title', text: 'Rateio de 12/2026')
      expect(Atua::TransportDocument.count).to eq(3)
      expect(FreightSplit.count).to eq(1)
      expect(page).to have_css('.counter-card', text: "CT-es rateados\n1")
      expect(page).to have_css('.counter-card', text: "CT-es sem rateio\n2")
      expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 15.000,00")
      expect(page).to have_css('.counter-card', text: "Frete sem rateio\nR$ 45.000,00")
      expect(customers_rows).to eq(
        [
          ['Cliente', 'Rateados', 'Sem rateio', 'Frete rateado', 'Frete sem rateio', 'Frete total', 'Rateio'],
          ['USIMINAS IPATINGA', '1', '1', 'R$ 33.000,00', 'R$ 25.000,00', 'R$ 58.000,00', 'Parcial'],
          ['USIMINAS CUBATAO', '0', '1', 'R$ 0,00', 'R$ 20.000,00', 'R$ 20.000,00', 'Sem rateio'],
          ['Total', '1', '2', 'R$ 33.000,00', 'R$ 45.000,00', 'R$ 78.000,00', ''],
        ],
      )
      expect(unsplit_rows).to eq(
        [
          ['Número', 'Emitido em', 'Tomador', 'Origem', 'Destinatário', 'Frete', 'Motivo'],
          ['75145', '20/12/2026', 'USIMINAS IPATINGA', 'IPATINGA/MG', 'ACINDAR', 'R$ 25.000,00', 'Destinatário fora das regras'],
          ['75144', '10/12/2026', 'USIMINAS CUBATAO', 'CUBATAO/SP', 'FERROSIDER S/A', 'R$ 20.000,00', 'Origem fora das regras'],
        ],
      )

      click_on 'Voltar ao rateio'

      expect(page).to have_current_path(freight_split_summary_path(month: '2026-12'))
    end

    scenario 'sorts the customers and the unsplit CT-es of the month on the server' do
      visit freight_split_summary_month_path('2026-12')

      within('#freight_split_month_customers table') { click_on 'Cliente' }

      expect(page).to have_current_path(freight_split_summary_month_path('2026-12', customers_sort: :customer, customers_direction: :asc))
      expect(customers_rows.drop(1).map(&:first)).to eq(['USIMINAS CUBATAO', 'USIMINAS IPATINGA', 'Total'])

      within('#freight_split_month_documents table') { click_on 'Frete' }

      expect(page).to have_current_path(
        freight_split_summary_month_path('2026-12', customers_sort: :customer, customers_direction: :asc, sort: :gross, direction: :desc),
      )
      expect(customers_rows.drop(1).map(&:first)).to eq(['USIMINAS CUBATAO', 'USIMINAS IPATINGA', 'Total'])
      expect(unsplit_rows.drop(1).map(&:first)).to eq(%w[75145 75144])
    end

    scenario 'goes back to the summary of the same month' do
      visit freight_split_summary_month_path('2026-09')

      click_on 'Voltar ao rateio'

      expect(page).to have_current_path(freight_split_summary_path(month: '2026-09'))
      expect(page).to have_css('.table-card-title', text: 'CT-es rateados, CT-es e CEs da Arcelor de 09/2026')
    end

    scenario 'shows the empty state for a month without CT-es' do
      visit freight_split_summary_month_path('2026-09')

      expect(page).to have_css('.page-title', text: 'Rateio de 09/2026')
      expect(page).to have_css('.counter-card', text: "CT-es rateados\n0")
      expect(page).to have_text('Nenhum registro encontrado', count: 2)
    end
  end

  context 'when the owner reads how the export split works' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS']) }

    def explanation_items
      all('#freight_split_summary_explanation li').map(&:text)
    end

    before { login_as(owner, scope: :user) }

    context 'with the Ferrosider rule readjusted in January' do
      let!(:december_rule) { create(:freight_split_rule, tenant:, customer_group: usiminas) }
      let!(:january_rule) do
        create(:freight_split_rule, tenant:, customer_group: usiminas, rate_cents: 55_000, valid_month: Date.new(2027, 1, 1))
      end
      let!(:other_rule) do
        create(:freight_split_rule, tenant: other_tenant, name: 'Outra x Ferrosider', rate_cents: 90_000, international_plate: 'INT9Z99')
      end

      scenario 'explains the export share of the rule in force in the month and the Arcelor CEs' do
        visit freight_split_summary_path(month: '2026-12')

        expect(FreightSplitRule.count).to eq(3)
        expect(page).to have_css('#freight_split_summary_explanation', text: 'Como funciona o rateio')
        expect(explanation_items).to eq(
          [
            'Usiminas x Ferrosider: R$ 500,00 por tonelada vão para a exportação (placa INT6R01, motorista JECI FERREIRA DE SOUZA JUNIOR). ' \
            'O resto do frete fica com a frota (caminhão e motorista do CT-e).',
            'Arcelor: o CT-e é o trecho nacional e todo o seu frete fica com a frota. O CE é o trecho internacional, conta como ' \
            'exportação e leva o peso da carga.',
            'O total da empresa não muda: o rateio só separa quanto é da frota e quanto é da exportação.',
          ],
        )
      end

      scenario 'shows the readjusted rate in the month it is valid' do
        visit freight_split_summary_path(month: '2027-01')

        expect(explanation_items.first).to start_with('Usiminas x Ferrosider: R$ 550,00 por tonelada vão para a exportação')
        expect(page).to have_no_text('R$ 500,00 por tonelada')
        expect(page).to have_no_text('INT9Z99')
      end
    end

    context 'with a rule whose rate per ton stays with the fleet' do
      let!(:cubatao_rule) do
        create(:freight_split_rule, tenant:, customer_group: usiminas, name: 'Usiminas Cubatão x Ferrosider', origin_city: 'Cubatão',
                                    origin_state: 'SP', rate_cents: 42_000, rate_target_type: 'fleet')
      end

      scenario 'explains that the rest of the freight goes to the export' do
        visit freight_split_summary_path(month: '2026-12')

        expect(FreightSplitRule.count).to eq(1)
        expect(explanation_items.first).to eq(
          'Usiminas Cubatão x Ferrosider: R$ 420,00 por tonelada ficam com a frota (caminhão e motorista do CT-e). O resto do frete vai ' \
          'para a exportação (placa INT6R01, motorista JECI FERREIRA DE SOUZA JUNIOR).',
        )
      end
    end

    context 'without an active split rule' do
      let!(:deactivated_rule) { create(:freight_split_rule, tenant:, customer_group: usiminas, activated_at: nil) }

      scenario 'explains only the Arcelor CEs and the company total' do
        visit freight_split_summary_path(month: '2026-12')

        expect(FreightSplitRule.count).to eq(1)
        expect(explanation_items).to eq(
          [
            'Arcelor: o CT-e é o trecho nacional e todo o seu frete fica com a frota. O CE é o trecho internacional, conta como ' \
            'exportação e leva o peso da carga.',
            'O total da empresa não muda: o rateio só separa quanto é da frota e quanto é da exportação.',
          ],
        )
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }

    before { login_as(operator, scope: :user) }

    context 'without access to the split summary' do
      scenario 'is sent back with an access denied message and does not see the exports menu' do
        visit freight_split_summary_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(page).to have_no_link('Exportações')
      end

      scenario 'cannot open the customers of a month' do
        visit freight_split_summary_month_path('2026-10')

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the split summary' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'opens the summary' do
        visit freight_split_summary_path

        expect(page).to have_current_path(freight_split_summary_path)
        expect(page).to have_css('.counter-card', text: "Documentos\n0")
      end
    end
  end

  context 'on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      usiminas = create(:customer_group, tenant:, name: 'USIMINAS', terms: ['USIMINAS'])
      create(:atua_customer, tenant:, code: 501, name: 'USIMINAS', customer_group: usiminas)
      create(:freight_split, tenant:, freight_split_rule: create(:freight_split_rule, tenant:, customer_group: usiminas),
                             transport_document: create(:atua_transport_document, tenant:, number: '75139', payer_code: 501,
                                                                                  taker_name: 'USIMINAS IPATINGA',
                                                                                  issued_at: Time.zone.local(2026, 10, 5, 9)))
      login_as(owner, scope: :user)
      use_mobile_screen
    end

    scenario 'keeps the month filter, the CT-e and the export share without horizontal scroll' do
      visit freight_split_summary_path(month: '2026-10')

      expect(page).to have_link('Clientes de 10/2026')
      expect(page).to have_css('#freight_split_summary_explanation', text: 'R$ 500,00 por tonelada vão para a exportação')
      expect(page).to have_css('td', text: 'CT-e 75139')
      expect(page).to have_no_css('th', text: 'Peso')
      expect(page).to have_no_css('th', text: 'Frota')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'keeps the customer and the split status of the month without horizontal scroll' do
      visit freight_split_summary_month_path('2026-10')

      expect(page).to have_css('td', text: 'Com rateio')
      expect(page).to have_no_css('th', text: 'Frete rateado')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'sorts the split CT-es of the month from the sort menu' do
      visit freight_split_summary_path(month: '2026-10')

      within('#freight_split_summary_documents .table-card-header') do
        click_on 'Ordenar por'
        click_on 'Exportação'
      end

      expect(page).to have_current_path(freight_split_summary_path(month: '2026-10', sort: :international, direction: :desc))
    end
  end
end
