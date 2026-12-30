require 'rails_helper'

describe 'Fiscal cancellations of the transport documents' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'CT-es', slug: 'transport_documents', writable: false) }
  let!(:original) do
    create(:atua_transport_document, tenant:, number: '74370', plate: 'RHJ4G60', taker_name: 'GERDAU', issued_at: Time.zone.local(2026, 10, 7, 20, 28), freight_cents: 1_542_235)
  end
  let!(:replacement) do
    create(:atua_transport_document, tenant:, number: '76669', plate: 'RHJ4G60', issued_at: Time.zone.local(2026, 12, 21, 13), freight_cents: 1_516_818)
  end

  before { travel_to Time.zone.local(2026, 12, 21, 14, 30) }

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'marks a document as canceled in the SEFAZ and reverts it', :js do
      visit transport_document_path(original)
      click_on 'Cancelado na SEFAZ'

      within('#fiscal_cancellation_modal') do
        expect(page).to have_text('O CT-e 74370 deixa de contar')
        fill_in 'Data do cancelamento', with: Date.new(2026, 10, 6)
        click_on 'Confirmar cancelamento'
        expect(page).to have_text('não pode ser antes da emissão do CT-e')
        expect(original.reload).not_to be_fiscally_canceled

        fill_in 'Data do cancelamento', with: Date.new(2026, 12, 21)
        fill_in 'Observação', with: 'Refeito no 76669'
        click_on 'Confirmar cancelamento'
      end

      expect(page).to have_text('CT-e 74370 marcado como cancelado na SEFAZ.')
      expect(page).to have_current_path(fiscal_cancellations_transport_documents_path)
      expect(original.reload).to have_attributes(fiscally_canceled_at: Time.zone.local(2026, 12, 21), fiscal_cancellation_note: 'Refeito no 76669',
                                                 fiscal_cancellation_recorded_by: owner)

      accept_confirm { find("a[title='Reverter']").click }

      expect(page).to have_text('CT-e 74370 voltou a contar no BI.')
      expect(page).to have_text('Nenhum registro encontrado')
      expect(original.reload).to be_active
      expect(original).not_to be_fiscally_canceled
    end

    context 'with a canceled document of each tenant' do
      let!(:stranger) { create(:atua_transport_document, tenant: other_tenant, number: '99001') }

      before do
        [original, stranger].each do |transport_document|
          TransportDocuments::RecordFiscalCancellationCommand.call(transport_document, canceled_on: Date.new(2026, 12, 21), note: 'Refeito', user: owner)
        end
      end

      scenario 'counts a reissued document only once and lists the canceled one apart' do
        visit transport_documents_path

        expect(all('.counter-card').map { |card| card.text.squish }).to eq(['CT-es válidos 1'])
        expect(page).to have_text('76669')
        expect(page).to have_no_text('74370')

        click_on 'Cancelados na SEFAZ'

        expect(Atua::TransportDocument.count).to eq(3)
        expect(html_table_to_rows).to eq(
          [
            ['Número', 'Emitido em', 'Grupo de clientes', 'Frete bruto', 'Cancelado na SEFAZ em', 'Observação do cancelamento na SEFAZ', 'Marcado por', 'Ações'],
            ['74370 - RHJ4G60', '07/10/2026', 'GERDAU', 'R$ 15.422,35', '21/12/2026', 'Refeito', 'Bruna Dona em 21/12/2026 14:30', ''],
          ],
        )
      end

      scenario 'filters the canceled documents by number' do
        visit fiscal_cancellations_transport_documents_path(number: '76669')

        expect(page).to have_text('Nenhum registro encontrado')
      end

      scenario 'does not revert a document of another tenant' do
        page.driver.submit :delete, transport_document_fiscal_cancellation_path(stranger), {}

        expect(page.status_code).to eq(404)
        expect(stranger.reload).to be_fiscally_canceled
      end

      scenario 'fits the listing on a phone', :js do
        use_mobile_screen
        visit fiscal_cancellations_transport_documents_path

        expect(page).to have_text('74370')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end

    scenario 'does not mark a document of another tenant' do
      stranger = create(:atua_transport_document, tenant: other_tenant, number: '99001')

      page.driver.submit :post, transport_document_fiscal_cancellation_path(stranger), { transport_document_fiscal_cancellation: { canceled_on: '2026-12-21' } }

      expect(page.status_code).to eq(404)
      expect(stranger.reload).not_to be_fiscally_canceled
    end
  end

  context 'when a user who can only read is signed in' do
    let!(:reader) { create(:user, tenant:) }
    let!(:access) { create(:access, user: reader, resource:, reads: true) }

    before { login_as(reader, scope: :user) }

    scenario 'shows neither the button nor the revert action, and refuses the mark' do
      visit transport_document_path(original)

      expect(page).to have_text('CT-e 74370')
      expect(page).to have_no_link('Cancelado na SEFAZ')

      page.driver.submit :post, transport_document_fiscal_cancellation_path(original), { transport_document_fiscal_cancellation: { canceled_on: '2026-12-21' } }
      expect(original.reload).not_to be_fiscally_canceled

      original.update!(fiscally_canceled_at: Time.current, fiscal_cancellation_recorded_at: Time.current, removed_from_atua_at: Time.current)
      visit fiscal_cancellations_transport_documents_path

      expect(page).to have_text('74370')
      expect(page).to have_no_css("a[title='Reverter']")
    end
  end
end
