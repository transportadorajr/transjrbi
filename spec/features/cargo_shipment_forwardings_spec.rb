require 'rails_helper'

describe 'Cargo shipment forwardings' do
  before do
    travel_to Time.zone.local(2026, 12, 14, 9)
    login_as(owner, scope: :user)
  end

  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Programação de embarques', slug: 'cargo_shipments') }
  let!(:freight) { create(:resource, name: 'Valores do frete da carga', slug: 'cargo_shipment_freight') }
  let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }
  let!(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let!(:driver_position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:carioca) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', job_position: driver_position) }

  context 'when there are open and forwarded shipments' do
    let!(:gerdau) do
      create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'GERDAU', destination_city: nil, destination_state: 'SP', weight_tons: 30,
                              sender_name: 'USINA MARINGÁ', recipient_name: 'CONSTRUTORA MINAS', freight_rate_type: 'per_ton', freight_rate_cents: 100_00,
                              delivery_on: Date.new(2026, 12, 16), delivery_time: '07:00', axles: [5, 6], body_type: %w[low_side],
                              unloading_contact_name: 'Paulo', unloading_contact_phone: '44999990000')
    end
    let!(:forwarded) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'USIMINAS', forwarding_note: 'GILSON') }
    let!(:canceled) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'UNIDAS', canceled_at: Time.current) }
    let!(:stranger) { create(:cargo_shipment, tenant: other_tenant, customer_name: 'CARGA DE OUTRA') }

    scenario 'lists only the open shipments with the schedule and the unloading contact' do
      visit cargo_shipments_path
      within('#cargo_shipment_tabs') { click_on 'Encaminhamento' }

      expect(page).to have_current_path(cargo_shipment_forwardings_path)
      expect(CargoShipment.count).to eq(4)
      expect(html_table_to_rows).to eq(
        [
          ['Data de carregamento', 'Entrega', 'Cliente tomador', 'Remetente', 'Destinatário', 'Toneladas', 'Valor do frete',
           'Ações'],
          ['14/12/2026', '16/12/2026 07h00', 'GERDAU 14/12/2026 · CONSTRUTORA MINAS · SP · R$ 3.000,00', 'USINA MARINGÁ Maringá - PR',
           'CONSTRUTORA MINAS SP Paulo · (44) 99999-0000', '30 t 5 ou 6 eixos · Grade baixa', 'R$ 3.000,00', ''],
        ],
      )
    end

    scenario 'links the driver and the plate and keeps the data of the shipment', :js do
      visit cargo_shipment_forwardings_path
      click_link 'Encaminhar carga'

      expect(dl_to_hash('#cargo_shipment_data')).to eq(
        'CLIENTE TOMADOR' => 'GERDAU', 'CNPJ DO CLIENTE' => '-', 'NÚMERO DO PEDIDO' => '-', 'DATA DE CARREGAMENTO' => '14/12/2026',
        'ENTREGA' => '16/12/2026 07h00', 'REMETENTE' => 'USINA MARINGÁ', 'ORIGEM' => 'Maringá - PR', 'DESTINATÁRIO' => 'CONSTRUTORA MINAS',
        'DESTINO' => 'SP', 'CONTATO NA DESCARGA' => 'Paulo · (44) 99999-0000', 'TONELADAS' => '30 t', 'EIXOS' => '5 ou 6 eixos',
        'CARROCERIA' => 'Grade baixa', 'PRIORIDADE' => 'Não', 'OBSERVAÇÕES' => '-', 'MODALIDADE DO FRETE' => 'Por tonelada (R$/t)',
        'VALOR POR TONELADA' => 'R$ 100,00', 'VALOR TOTAL DO FRETE' => 'R$ 3.000,00'
      )
      within('#cargo_shipment_employee_select') do
        find('.select2-trigger').click
        find('.select2-option', text: 'JOSÉ DA SILVA (CARIOCA)').click
      end
      fill_in 'Placa do cavalo', with: 'rhj-4e07'
      fill_in 'Placa da carreta', with: 'bbb-2b22'
      expect { click_on 'Salvar encaminhamento' }.not_to change(CargoShipment, :count)

      expect(page).to have_text('Carga encaminhada com sucesso.')
      expect(gerdau.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07', trailer_plate: 'BBB2B22', status: :forwarded, delivery_time: '07:00',
                                               unloading_contact_name: 'Paulo', unloading_contact_phone: '44999990000',
                                               weight_tons: BigDecimal('30'), axles: [5, 6])
      within('#cargo_shipment_history') do
        expect(page).to have_text('Motorista')
        expect(page).to have_text('JOSÉ DA SILVA')
        expect(page).to have_text('RHJ4E07')
        expect(page).to have_text('Placa da carreta')
        expect(page).to have_text('BBB2B22')
      end
      expect(page).to have_text('CARIOCA · RHJ4E07 · BBB2B22')
    end

    context 'when the driver has a contact of the Copiloto' do
      let!(:instance) { create(:evolution_instance, tenant:) }
      let!(:contact) { create(:copilot_contact, tenant:, employee: carioca, phone: '44999990001') }

      scenario 'warns the driver by WhatsApp when the shipment is forwarded and when it is canceled' do
        visit edit_cargo_shipment_forwarding_path(gerdau)
        find('input[name="cargo_shipment_assignment[employee_id]"]', visible: :hidden).set(carioca.id)
        fill_in 'Placa do cavalo', with: 'RHJ4E07'

        expect { click_on 'Salvar encaminhamento' }
          .to not_change(CargoShipment, :count)
          .and have_enqueued_job(Whatsapp::SendMessageJob)
          .with(phone: '+5544999990001', text: a_string_including('uma carga foi programada para você', 'RHJ4E07'), tenant_id: tenant.id)
        expect(gerdau.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07')
        expect(page).to have_no_css('#cargo_shipment_driver_alert')

        expect { page.driver.submit :patch, cancel_cargo_shipment_path(gerdau), { cargo_shipment_cancellation: { change_reason_type: 'no_vehicle' } } }
          .to have_enqueued_job(Whatsapp::SendMessageJob).with(hash_including(text: a_string_including('a sua carga foi cancelada')))
      end
    end

    scenario 'alerts that the driver without a contact does not receive the notices' do
      visit edit_cargo_shipment_forwarding_path(gerdau)
      find('input[name="cargo_shipment_assignment[employee_id]"]', visible: :hidden).set(carioca.id)
      fill_in 'Placa do cavalo', with: 'RHJ4E07'

      expect { click_on 'Salvar encaminhamento' }
        .to not_change(CargoShipment, :count)
        .and not_have_enqueued_job(Whatsapp::SendMessageJob)

      expect(gerdau.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07')
      expect(page).to have_css('#cargo_shipment_driver_alert', text: 'JOSÉ DA SILVA não recebe os avisos desta carga por WhatsApp.')

      page.driver.submit :patch, cancel_cargo_shipment_path(gerdau), { cargo_shipment_cancellation: { change_reason_type: 'no_vehicle' } }

      expect(gerdau.reload).to be_canceled
      expect(page).to have_css('#cargo_shipment_driver_alert')
    end

    scenario 'requires the plate for a driver of the fleet' do
      visit edit_cargo_shipment_forwarding_path(gerdau)
      find('input[name="cargo_shipment_assignment[employee_id]"]', visible: :hidden).set(carioca.id)
      expect { click_on 'Salvar encaminhamento' }.not_to change(CargoShipment, :count)

      expect(page).to have_text('Placa do cavalo não pode ficar em branco')
      expect(gerdau.reload.employee).to be_nil
    end

    scenario 'forwards without the plate of the trailer' do
      visit edit_cargo_shipment_forwarding_path(gerdau)
      find('input[name="cargo_shipment_assignment[employee_id]"]', visible: :hidden).set(carioca.id)
      fill_in 'Placa do cavalo', with: 'RHJ4E07'
      expect { click_on 'Salvar encaminhamento' }.not_to change(CargoShipment, :count)

      expect(gerdau.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07', trailer_plate: nil, status: :forwarded)
    end

    context 'when the fleet has trailers' do
      let!(:trailer) { create(:atua_vehicle, tenant:, plate: 'CAR1A01', ownership: 'Próprio', category: 'Carreta') }
      let!(:third_party_trailer) { create(:atua_vehicle, tenant:, plate: 'TER1A01', ownership: 'Terceiro', category: 'Carreta') }
      let!(:stranger_trailer) { create(:atua_vehicle, tenant: other_tenant, plate: 'OUT1A01', ownership: 'Próprio', category: 'Carreta') }

      scenario 'suggests only the trailers of the own fleet' do
        visit edit_cargo_shipment_forwarding_path(gerdau)

        expect(all('#assignment_trailer_plates option', visible: :all).map(&:value)).to eq(%w[CAR1A01])
      end
    end

    context 'when there is a third party driver' do
      let!(:third_party_position) { create(:job_position, tenant:, name: 'MOTORISTA TERCEIRO', area_type: 'third_party_driver') }
      let!(:amaral) { create(:employee, tenant:, name: 'AMARAL BIGOLIN', legal_id: nil, job_position: third_party_position) }

      scenario 'chooses the third party in the list of drivers', :js do
        visit edit_cargo_shipment_forwarding_path(gerdau)
        expect(page).to have_field('Placa da carreta')
        expect(page).to have_no_field('Terceiro ou outro encaminhamento')
        within('#cargo_shipment_employee_select') do
          find('.select2-trigger').click
          find('.select2-option', text: 'AMARAL BIGOLIN · terceiro').click
        end
        fill_in 'Placa do cavalo', with: 'TER2B22'
        fill_in 'Placa da carreta', with: 'TER3C33'
        expect { click_on 'Salvar encaminhamento' }.not_to change(CargoShipment, :count)

        expect(page).to have_text('Carga encaminhada com sucesso.')
        expect(page).to have_no_css('#cargo_shipment_driver_alert')
        expect(gerdau.reload).to have_attributes(employee: amaral, plate: 'TER2B22', trailer_plate: 'TER3C33', status: :forwarded)
      end

      scenario 'replaces the third party written before by a driver, with the reason', :js do
        visit edit_cargo_shipment_forwarding_path(forwarded)
        expect(page).to have_css('#cargo_shipment_previous_third_party', text: 'Encaminhada para o terceiro GILSON.')
        expect(page).to have_css('#cargo_shipment_change_reason')
        within('#cargo_shipment_employee_select') do
          find('.select2-trigger').click
          find('.select2-option', text: 'AMARAL BIGOLIN').click
        end
        fill_in 'Placa do cavalo', with: 'TER2B22'
        select 'Ajuste de logística', from: 'Motivo'
        click_on 'Salvar encaminhamento'

        expect(page).to have_text('Carga encaminhada com sucesso.')
        expect(forwarded.reload).to have_attributes(employee: amaral, plate: 'TER2B22', forwarding_note: nil)
        within('#cargo_shipment_history') { expect(page).to have_text('GILSON') }
      end
    end

    scenario 'opens the shipment again when the forwarding is removed' do
      visit cargo_shipment_path(forwarded)
      click_on 'Alterar encaminhamento'
      select 'Solicitação do motorista', from: 'Motivo'
      expect { click_on 'Salvar encaminhamento' }.not_to change(CargoShipment, :count)

      expect(page).to have_text('Encaminhamento removido. A carga voltou a ficar aberta.')
      expect(forwarded.reload.status).to eq(:open)
    end

    context 'when the fleet has many drivers' do
      let!(:drivers) do
        Array.new(10) { |index| create(:employee, tenant:, name: "MOTORISTA #{index}", legal_id: nil, job_position: driver_position) }
      end

      scenario 'opens the list of drivers downwards over the card', :js do
        page.current_window.resize_to(1366, 768)
        visit edit_cargo_shipment_forwarding_path(gerdau)

        expect_select2_over_modal('#cargo_shipment_employee_select')
        expect(page).to have_css('#cargo_shipment_employee_select .select2-option', count: drivers.size + 1)
      end

      scenario 'opens the list of drivers downwards over the card on a phone screen', :js do
        use_mobile_screen(width: 360, height: 480)
        visit edit_cargo_shipment_forwarding_path(gerdau)

        expect_select2_over_modal('#cargo_shipment_employee_select')
        expect(page).to have_css('#cargo_shipment_employee_select .select2-option', count: drivers.size + 1)
      end
    end

    context 'when the shipment is forwarded to a driver of the fleet' do
      let!(:gilson) { create(:employee, tenant:, name: 'GILSON SOUZA', legal_id: nil, job_position: driver_position) }
      let!(:forwarded) { create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'USIMINAS', employee: carioca, plate: 'RHJ4E07') }

      scenario 'replaces the driver only with the reason, shown in the history', :js do
        visit edit_cargo_shipment_forwarding_path(forwarded)
        use_mobile_screen
        expect(page).to have_no_css('#cargo_shipment_change_reason')
        within('#cargo_shipment_employee_select') do
          find('.select2-trigger').click
          find('.select2-option', text: 'GILSON SOUZA').click
        end
        expect(page).to have_css('#cargo_shipment_change_reason')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
        click_on 'Salvar encaminhamento'

        expect(page).to have_text('Motivo não pode ficar em branco')
        expect(forwarded.reload.employee).to eq(carioca)
        select 'Ajuste de logística', from: 'Motivo'
        expect do
          click_on 'Salvar encaminhamento'
          expect(page).to have_text('Carga encaminhada com sucesso.')
        end.to change(CargoShipmentVersion, :count).by(1).and not_change(CargoShipment, :count)

        expect(forwarded.reload).to have_attributes(employee: gilson, plate: 'RHJ4E07')
        expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'logistics_adjustment')
        expect(page).to have_text(/histórico de alterações/i)
        expect(html_table_to_rows(table: find('#cargo_shipment_history table')).second)
          .to eq(['14/12/2026 09:00 Bruna Dona', 'Motorista Ajuste de logística', 'GILSON SOUZA'])
      end
    end

    scenario 'does not open a canceled shipment' do
      visit edit_cargo_shipment_forwarding_path(canceled)

      expect(page.status_code).to eq(404)
    end

    scenario 'does not open a shipment of another tenant' do
      visit edit_cargo_shipment_forwarding_path(stranger)

      expect(page.status_code).to eq(404)
    end

    scenario 'does not forward a shipment of another tenant through a forged request' do
      page.driver.submit :patch, cargo_shipment_forwarding_path(stranger), { cargo_shipment_assignment: { employee_id: carioca.id, plate: 'RHJ4E07' } }

      expect(page.status_code).to eq(404)
      expect(stranger.reload).to have_attributes(employee: nil, plate: nil)
    end

    scenario 'keeps the forward button visible on a computer', :js do
      page.current_window.resize_to(1440, 900)
      visit cargo_shipment_forwardings_path

      expect(find_link('Encaminhar carga').evaluate_script('this.getBoundingClientRect().right <= window.innerWidth')).to be(true)
      expect(page.evaluate_script("(table => table.scrollWidth <= table.clientWidth)(document.querySelector('.table-responsive'))")).to be(true)
    end

    scenario 'fits a phone', :js do
      visit cargo_shipment_forwardings_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'CLIENTE TOMADOR')
      expect(page).to have_no_css('th', text: 'DESTINATÁRIO')
      expect(page).to have_text('14/12/2026 · CONSTRUTORA MINAS · SP · R$ 3.000,00')
      expect(find_link('Encaminhar carga').evaluate_script('this.getBoundingClientRect().right <= window.innerWidth')).to be(true)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

      click_link 'Encaminhar carga'

      expect(page).to have_field('Placa do cavalo')
      expect(page).to have_field('Placa da carreta')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
