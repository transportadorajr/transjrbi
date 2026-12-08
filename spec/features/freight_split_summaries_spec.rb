require 'rails_helper'

describe 'Freight split summary' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Rateio de exportação', slug: 'freight_split_summary') }

  def months_rows
    html_table_to_rows(table: find('#freight_split_summary_months table'))
  end

  def documents_rows
    html_table_to_rows(table: find('#freight_split_summary_documents table'))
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
        expect(page).to have_css('.counter-card', text: "CT-es rateados\n0")
        expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 0,00")
        expect(page).to have_no_table
        expect(page).to have_text('Nenhum registro encontrado')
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

      scenario 'shows the split totals by month and the split CT-es from the exports menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Exportações'
          click_on 'Rateio de exportação'
        end

        expect(page).to have_current_path(freight_split_summary_path)
        expect(FreightSplit.count).to eq(4)
        expect(page).to have_css('.counter-card', text: "CT-es rateados\n3")
        expect(page).to have_css('.counter-card', text: "Peso\n83,500 t")
        expect(page).to have_css('.counter-card', text: "Total da frota\nR$ 41.750,00")
        expect(page).to have_css('.counter-card', text: "Total da exportação\nR$ 46.250,00")
        expect(months_rows).to eq(
          [
            ['Mês', 'CT-es', 'Peso', 'Frete', 'Frota', 'Exportação'],
            ['11/2026', '1', '25,000 t', 'R$ 25.000,00', 'R$ 12.500,00', 'R$ 12.500,00'],
            ['10/2026', '2', '58,500 t', 'R$ 63.000,00', 'R$ 29.250,00', 'R$ 33.750,00'],
            ['Total', '3', '83,500 t', 'R$ 88.000,00', 'R$ 41.750,00', 'R$ 46.250,00'],
          ],
        )
        expect(documents_rows).to eq(
          [
            ['Número', 'Emitido em', 'Placa', 'Motorista', 'Peso', 'Frete', 'Frota', 'Exportação'],
            ['75310', '03/11/2026', 'RTB4F49', 'JOSE DA SILVA', '25,000 t', 'R$ 25.000,00', 'R$ 12.500,00', 'R$ 12.500,00'],
            ['75200', '31/10/2026', 'SHX1A23', 'PEDRO SOUZA', '28,500 t', 'R$ 30.000,00', 'R$ 14.250,00', 'R$ 15.750,00'],
            ['75139', '05/10/2026', 'RTB4F49', 'JOSE DA SILVA', '30,000 t', 'R$ 33.000,00', 'R$ 15.000,00', 'R$ 18.000,00'],
          ],
        )
        expect(page).to have_no_text('99999')
      end

      scenario 'sorts the split CT-es by the export share and by the driver on the server' do
        visit freight_split_summary_path

        within('#freight_split_summary_documents table') { click_on 'Exportação' }

        expect(page).to have_current_path(freight_split_summary_path(sort: :international, direction: :desc))
        expect(documents_rows.drop(1).map { |row| [row.first, row.last] }).to eq(
          [['75139', 'R$ 18.000,00'], ['75200', 'R$ 15.750,00'], ['75310', 'R$ 12.500,00']],
        )

        within('#freight_split_summary_documents table') { click_on 'Motorista' }

        expect(page).to have_current_path(freight_split_summary_path(sort: :driver_name, direction: :asc))
        expect(documents_rows.drop(1).pluck(3)).to eq(['JOSE DA SILVA', 'JOSE DA SILVA', 'PEDRO SOUZA'])
      end

      scenario 'filters the totals and the CT-es by the issue period' do
        visit freight_split_summary_path

        within('#filtersModal') do
          fill_in 'Emitidos a partir de', with: '2026-10-01'
          fill_in 'Emitidos até', with: '2026-10-31'
          click_on 'Aplicar Filtros'
        end

        expect(page).to have_current_path(/start_date=2026-10-01&end_date=2026-10-31/)
        expect(page).to have_css('.counter-card', text: "CT-es rateados\n2")
        expect(months_rows).to eq(
          [
            ['Mês', 'CT-es', 'Peso', 'Frete', 'Frota', 'Exportação'],
            ['10/2026', '2', '58,500 t', 'R$ 63.000,00', 'R$ 29.250,00', 'R$ 33.750,00'],
            ['Total', '2', '58,500 t', 'R$ 63.000,00', 'R$ 29.250,00', 'R$ 33.750,00'],
          ],
        )
        expect(documents_rows.drop(1).map(&:first)).to eq(%w[75200 75139])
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
    end

    context 'with read access to the split summary' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'opens the summary' do
        visit freight_split_summary_path

        expect(page).to have_current_path(freight_split_summary_path)
        expect(page).to have_css('.counter-card', text: "CT-es rateados\n0")
      end
    end
  end

  context 'on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      create(:freight_split, tenant:, transport_document: create(:atua_transport_document, tenant:, number: '75139',
                                                                                           issued_at: Time.zone.local(2026, 10, 5, 9)))
      login_as(owner, scope: :user)
      use_mobile_screen
    end

    scenario 'keeps the month, the CT-e and the export share without horizontal scroll' do
      visit freight_split_summary_path

      expect(page).to have_css('td', text: '10/2026')
      expect(page).to have_css('td', text: '75139')
      expect(page).to have_no_css('th', text: 'Peso')
      expect(page).to have_no_css('th', text: 'Frota')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'sorts the split CT-es from the sort menu' do
      visit freight_split_summary_path

      within('#freight_split_summary_documents .table-card-header') do
        click_on 'Ordenar por'
        click_on 'Exportação'
      end

      expect(page).to have_current_path(freight_split_summary_path(sort: :international, direction: :desc))
    end
  end
end
