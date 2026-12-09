require 'rails_helper'

describe 'Export billing' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Faturamento da exportação', slug: 'export_billing') }

  def months_rows
    html_table_to_rows(table: find('#export_billing_months table'))
  end

  def documents_rows
    html_table_to_rows(table: find('#export_billing_documents table'))
  end

  def customers_rows
    html_table_to_rows(table: find('#export_billing_customers table'))
  end

  context 'without a signed in user' do
    scenario 'redirects to the login screen' do
      visit export_billing_path

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'without export billing documents' do
      scenario 'shows zeroed counters and the empty state' do
        visit export_billing_path

        expect(Atua::TransportDocument.count).to eq(0)
        expect(page).to have_css('.counter-card', text: "Documentos\n0")
        expect(page).to have_css('.counter-card', text: "Total do faturamento\nR$ 0,00")
        expect(page).to have_no_table
        expect(page).to have_text('Nenhum registro encontrado')
      end

      scenario 'shows each counter in its own color' do
        visit export_billing_path

        expect(page).to have_css('.counter-value.value-primary', text: 'R$ 0,00', count: 1)
        expect(page).to have_css('.counter-value.value-purple', text: 'R$ 0,00')
        expect(page).to have_css('.counter-value.value-orange', text: 'R$ 0,00')
        expect(page).to have_css('.counter-value.value-dark', text: '0')
      end
    end

    context 'with billing CEs and split CT-es' do
      let!(:october_ce) do
        create(:atua_transport_document, tenant:, number: '9101', document_kind: 'ce', plate: 'INT6R00', taker_name: 'ARCELORMITTAL BRASIL',
                                         freight_cents: 2_000_000, issued_at: Time.zone.local(2026, 10, 5, 9))
      end
      let!(:october_cte) do
        create(:atua_transport_document, tenant:, number: '75200', plate: 'SHX1A23', taker_name: 'USIMINAS', freight_cents: 3_300_000,
                                         issued_at: Time.zone.local(2026, 10, 31, 23, 30))
      end
      let!(:november_cte) do
        create(:atua_transport_document, tenant:, number: '75310', plate: 'RTB4F49', taker_name: 'USIMINAS', freight_cents: 2_500_000,
                                         issued_at: Time.zone.local(2026, 11, 3, 8))
      end

      before do
        create(:freight_split, tenant:, transport_document: october_cte, fleet_amount_cents: 1_500_000, international_amount_cents: 1_800_000)
        create(:freight_split, tenant:, transport_document: november_cte, fleet_amount_cents: 1_250_000, international_amount_cents: 1_250_000)
        create(:atua_transport_document, tenant:, number: '9102', document_kind: 'ce', plate: 'INT6R00', freight_cents: 4_000_000,
                                         canceled_at: Time.current)
        create(:atua_transport_document, tenant:, number: '75400', plate: 'RTB4F49', freight_cents: 6_000_000)
        create(:atua_transport_document, tenant: other_tenant, number: '99999', document_kind: 'ce', plate: 'INT6R00')
      end

      scenario 'adds the billing CEs to the export share of the split CT-es from the exports menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Exportações'
          click_link 'Faturamento', href: export_billing_path
        end

        expect(page).to have_current_path(export_billing_path)
        expect(Atua::TransportDocument.count).to eq(6)
        expect(page).to have_css('.counter-card', text: "Total do faturamento\nR$ 50.500,00")
        expect(page).to have_css('.counter-card', text: "CEs de faturamento\nR$ 20.000,00")
        expect(page).to have_css('.counter-card', text: "Rateio de exportação\nR$ 30.500,00")
        expect(page).to have_css('.counter-card', text: "Documentos\n3")
        expect(months_rows).to eq(
          [
            ['Mês', 'Documentos', 'CEs de faturamento', 'Rateio de exportação', 'Total', 'Ações'],
            ['11/2026', '1', 'R$ 0,00', 'R$ 12.500,00', 'R$ 12.500,00', ''],
            ['10/2026', '2', 'R$ 20.000,00', 'R$ 18.000,00', 'R$ 38.000,00', ''],
            ['Total', '3', 'R$ 20.000,00', 'R$ 30.500,00', 'R$ 50.500,00', ''],
          ],
        )
        expect(documents_rows).to eq(
          [
            ['Número', 'Emitido em', 'Placa', 'Tomador', 'Frete', 'Faturamento'],
            ['75310', '03/11/2026', 'INT6R01', 'USIMINAS', 'R$ 25.000,00', 'R$ 12.500,00'],
            ['75200', '31/10/2026', 'INT6R01', 'USIMINAS', 'R$ 33.000,00', 'R$ 18.000,00'],
            ['9101', '05/10/2026', 'INT6R00', 'ARCELORMITTAL BRASIL', 'R$ 20.000,00', 'R$ 20.000,00'],
          ],
        )
        expect(page).to have_no_text('99999')
        expect(page).to have_no_text('9102')
        expect(page).to have_no_text('75400')
      end

      scenario 'shows the customers that billed in a month and where the split applies' do
        visit export_billing_path

        click_link 'Visualizar clientes de 10/2026'

        expect(page).to have_current_path(export_billing_month_path('2026-10'))
        expect(page).to have_css('.page-title', text: 'Faturamento de 10/2026')
        expect(Atua::TransportDocument.count).to eq(6)
        expect(page).to have_css('.counter-card', text: "Total do faturamento\nR$ 38.000,00")
        expect(page).to have_css('.counter-card', text: "Documentos\n2")
        expect(customers_rows).to eq(
          [
            ['Cliente', 'Documentos', 'CEs de faturamento', 'Rateio de exportação', 'Total', 'Rateio'],
            ['ARCELORMITTAL BRASIL', '1', 'R$ 20.000,00', 'R$ 0,00', 'R$ 20.000,00', 'Sem rateio'],
            ['USIMINAS', '1', 'R$ 0,00', 'R$ 18.000,00', 'R$ 18.000,00', 'Com rateio'],
            ['Total', '2', 'R$ 20.000,00', 'R$ 18.000,00', 'R$ 38.000,00', ''],
          ],
        )

        click_on 'Voltar ao faturamento'

        expect(page).to have_current_path(export_billing_path)
      end

      scenario 'sorts the customers of the month by name on the server' do
        visit export_billing_month_path('2026-10')

        within('#export_billing_customers table') { click_on 'Cliente' }

        expect(page).to have_current_path(export_billing_month_path('2026-10', sort: :customer, direction: :asc))
        expect(customers_rows.drop(1).map(&:first)).to eq(['ARCELORMITTAL BRASIL', 'USIMINAS', 'Total'])

        within('#export_billing_customers table') { click_on 'Cliente' }

        expect(customers_rows.drop(1).map(&:first)).to eq(['USIMINAS', 'ARCELORMITTAL BRASIL', 'Total'])
      end

      scenario 'keeps the issue period filter in the customers of the month and back' do
        visit export_billing_path(start_date: '2026-10-10', end_date: '2026-10-31')

        click_link 'Visualizar clientes de 10/2026'

        expect(page).to have_current_path(export_billing_month_path('2026-10', start_date: '2026-10-10', end_date: '2026-10-31'))
        expect(customers_rows).to eq(
          [
            ['Cliente', 'Documentos', 'CEs de faturamento', 'Rateio de exportação', 'Total', 'Rateio'],
            ['USIMINAS', '1', 'R$ 0,00', 'R$ 18.000,00', 'R$ 18.000,00', 'Com rateio'],
            ['Total', '1', 'R$ 0,00', 'R$ 18.000,00', 'R$ 18.000,00', ''],
          ],
        )

        click_on 'Voltar ao faturamento'

        expect(page).to have_current_path(export_billing_path(start_date: '2026-10-10', end_date: '2026-10-31'))
      end

      scenario 'shows the empty state for a month without billing' do
        visit export_billing_month_path('2026-09')

        expect(page).to have_css('.page-title', text: 'Faturamento de 09/2026')
        expect(page).to have_css('.counter-card', text: "Documentos\n0")
        expect(page).to have_text('Nenhum registro encontrado')
      end

      scenario 'sorts the documents by the taker and by the export billing amount on the server' do
        visit export_billing_path

        within('#export_billing_documents table') { click_on 'Tomador' }

        expect(page).to have_current_path(export_billing_path(sort: :taker_name, direction: :asc))
        expect(documents_rows.drop(1).pluck(0, 3)).to eq(
          [['9101', 'ARCELORMITTAL BRASIL'], %w[75310 USIMINAS], %w[75200 USIMINAS]],
        )

        within('#export_billing_documents table') { click_on 'Faturamento' }

        expect(page).to have_current_path(export_billing_path(sort: :export_billing, direction: :desc))
        expect(documents_rows.drop(1).map { |row| [row.first, row.last] }).to eq(
          [['9101', 'R$ 20.000,00'], ['75200', 'R$ 18.000,00'], ['75310', 'R$ 12.500,00']],
        )
      end

      scenario 'filters the totals and the documents by the issue period' do
        visit export_billing_path

        within('#filtersModal') do
          fill_in 'Emitidos a partir de', with: '2026-10-01'
          fill_in 'Emitidos até', with: '2026-10-31'
          click_on 'Aplicar Filtros'
        end

        expect(page).to have_current_path(/start_date=2026-10-01&end_date=2026-10-31/)
        expect(page).to have_css('.counter-card', text: "Total do faturamento\nR$ 38.000,00")
        expect(months_rows).to eq(
          [
            ['Mês', 'Documentos', 'CEs de faturamento', 'Rateio de exportação', 'Total', 'Ações'],
            ['10/2026', '2', 'R$ 20.000,00', 'R$ 18.000,00', 'R$ 38.000,00', ''],
            ['Total', '2', 'R$ 20.000,00', 'R$ 18.000,00', 'R$ 38.000,00', ''],
          ],
        )
        expect(documents_rows.drop(1).map(&:first)).to eq(%w[75200 9101])
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }

    before { login_as(operator, scope: :user) }

    context 'without access to the export billing' do
      scenario 'is sent back with an access denied message and does not see the exports menu' do
        visit export_billing_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(page).to have_no_link('Exportações')
      end

      scenario 'cannot open the customers of a month' do
        visit export_billing_month_path('2026-10')

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the export billing' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'opens the export billing' do
        visit export_billing_path

        expect(page).to have_current_path(export_billing_path)
        expect(page).to have_css('.counter-card', text: "Documentos\n0")
      end
    end
  end

  context 'on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      create(:atua_transport_document, tenant:, number: '9101', document_kind: 'ce', plate: 'INT6R00', taker_name: 'ARCELORMITTAL BRASIL',
                                       issued_at: Time.zone.local(2026, 10, 5, 9))
      login_as(owner, scope: :user)
      use_mobile_screen
    end

    scenario 'keeps the month, the document, the plate and the amount without horizontal scroll' do
      visit export_billing_path

      expect(page).to have_css('td', text: '10/2026')
      expect(page).to have_css('td', text: '9101')
      expect(page).to have_css('td', text: 'INT6R00')
      expect(page).to have_no_css('th', text: 'Tomador')
      expect(page).to have_no_css('th', text: 'CEs de faturamento')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'keeps the customer, the total and the split status of the month without horizontal scroll' do
      visit export_billing_month_path('2026-10')

      expect(page).to have_css('td', text: 'Sem rateio')
      expect(page).to have_css('td', text: 'ARCELORMITTAL BRASIL')
      expect(page).to have_no_css('th', text: 'CEs de faturamento')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'sorts the documents from the sort menu' do
      visit export_billing_path

      within('#export_billing_documents .table-card-header') do
        click_on 'Ordenar por'
        click_on 'Faturamento'
      end

      expect(page).to have_current_path(export_billing_path(sort: :export_billing, direction: :desc))
    end
  end
end
