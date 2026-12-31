require 'rails_helper'

describe 'Cargo shipment loading order PDF' do
  let!(:tenant) { create(:tenant, name: 'Transportadora JR Ltda', trade_name: 'Transportadora JR', legal_id: '55.444.333/0001-22') }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Programação de embarques', slug: 'cargo_shipments') }
  let!(:freight_resource) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
  let!(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let!(:driver) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', legal_id: '52998224725') }
  let!(:negotiator) { create(:employee, tenant:, name: 'NELSON NEGOCIADOR', legal_id: nil) }
  let!(:operator) { create(:employee, tenant:, name: 'OLGA RESPONSÁVEL', legal_id: nil) }
  let!(:customer) { create(:atua_customer, tenant:, code: 7201, name: 'RIO AZUL', document: '98.765.432/0001-10', document_digits: '98765432000110') }

  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  def loading_order_text(shipment)
    visit cargo_shipment_path(shipment, format: :pdf)

    PDF::Inspector::Text.analyze(page.body).strings.join
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'with a complete shipment forwarded to a driver of the fleet' do
      let!(:shipment) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer:, customer_name: 'RIO AZUL', order_number: 'PED-77', employee: driver,
                                plate: 'RHJ4E07', sender_name: 'USINA "NORTE"', recipient_name: 'DEPÓSITO SUL', destination_city: 'Santos',
                                delivery_on: Date.new(2026, 12, 16), delivery_time: '07:00', weight_tons: 32.5, axles: [6], body_type: %w[low_side],
                                unloading_contact_name: 'ANA', unloading_contact_phone: '44999990000', prioritized_at: Time.current,
                                notes: "Retirar no portão 2\nLevar lona", negotiator:, operator:, freight_rate_type: 'full',
                                freight_total_cents: 987_600)
      end

      scenario 'prints the data of the shipment, of the driver and the fields to fill in by hand' do
        visit cargo_shipment_path(shipment)

        expect(page).to have_link('Ordem de carregamento', href: cargo_shipment_path(shipment, format: :pdf))

        text = loading_order_text(shipment)

        expect(page.response_headers['Content-Type']).to include('application/pdf')
        expect(page.response_headers['Content-Disposition']).to include('inline').and include("ordem_carregamento_#{shipment.id}.pdf")
        expect(text).to include('Ficha da Ordem de Carregamento - Transportadora JR', 'Pedido nº PED-77', 'Transportadora JR Ltda', 'CNPJ 55.444.333/0001-22')
        expect(text).to include('14/12/2026', '16/12/2026 07h00', '32,5 t')
        expect(text).to include('RIO AZUL', '98.765.432/0001-10', 'USINA "NORTE"', 'Maringá', 'DEPÓSITO SUL', 'Santos', 'ANA · (44) 99999-0000')
        expect(text).to include('JOSÉ DA SILVA', '529.982.247-25', 'RHJ4E07', '6 eixos', 'Grade baixa', 'Retirar no portão 2', 'Levar lona')
        expect(text).to include('PLACA DA CARRETA', 'CHEGADA', 'SAÍDA', 'PESO CARREGADO', 'NOTA FISCAL', 'Responsável pelo carregamento')
        expect(text).to include('Gerado em 14/12/2026 09:00.')
        expect(PDF::Inspector::Page.analyze(page.body).pages.size).to eq(1)
      end

      scenario 'never prints the freight, the negotiator nor the responsible' do
        text = loading_order_text(shipment)

        expect(text).not_to include('9.876,00')
        expect(text).not_to match(/frete/i)
        expect(text).not_to include('NELSON NEGOCIADOR')
        expect(text).not_to include('OLGA RESPONSÁVEL')
      end
    end

    context 'with an open shipment that has only the required fields' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, destination_city: nil) }

      scenario 'prints the driver and the plates to be filled in by hand' do
        text = loading_order_text(shipment)

        expect(text).to include('CONSOLATA MARIALVA', 'MOTORISTA', 'CPF', 'PLACA DO CAVALO', 'PLACA DA CARRETA')
        expect(text).not_to include('Pedido nº')
        expect(text).not_to include('TRANSPORTADOR TERCEIRO')
      end
    end

    context 'with a shipment forwarded to a third party' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, forwarding_note: 'AMARAL BIGOLIN') }

      scenario 'prints the third party' do
        expect(loading_order_text(shipment)).to include('TRANSPORTADOR TERCEIRO', 'AMARAL BIGOLIN')
      end
    end

    context 'with a canceled shipment' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, canceled_at: Time.current) }

      scenario 'does not offer nor print the loading order' do
        visit cargo_shipment_path(shipment)

        expect(page).to have_button('Reabrir carga')
        expect(page).to have_no_link('Ordem de carregamento')

        visit cargo_shipment_path(shipment, format: :pdf)

        expect(page).to have_current_path(cargo_shipment_path(shipment))
        expect(page).to have_text('Uma carga cancelada não gera ordem de carregamento.')
      end
    end

    context 'with a shipment of another tenant' do
      let!(:shipment) { create(:cargo_shipment, tenant: other_tenant) }

      scenario 'answers not found' do
        visit cargo_shipment_path(shipment, format: :pdf)

        expect(page.status_code).to eq(404)
      end
    end

    context 'when the shipment is opened on a phone', :js do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }

      scenario 'shows only the icon of the button without overflowing the page' do
        visit cargo_shipment_path(shipment)
        use_mobile_screen(width: 360)

        expect(page).to have_css("a[title='Ordem de carregamento']")
        expect(page).to have_no_css("a[title='Ordem de carregamento'] span", text: 'Ordem de carregamento')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator_user) { create(:user, tenant:, user_type: :operator) }
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, employee: driver, plate: 'RHJ4E07') }

    before { login_as(operator_user, scope: :user) }

    scenario 'does not print the loading order without access to the shipments' do
      visit cargo_shipment_path(shipment, format: :pdf)

      expect(page.response_headers['Content-Type']).not_to include('application/pdf')
      expect(page).to have_no_text('JOSÉ DA SILVA')
    end

    context 'with read access to the shipments' do
      let!(:access) { create(:access, user: operator_user, resource:, reads: true) }

      scenario 'prints the loading order' do
        expect(loading_order_text(shipment)).to include('JOSÉ DA SILVA', 'RHJ4E07')
      end
    end
  end
end
