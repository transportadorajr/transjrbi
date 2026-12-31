require 'rails_helper'

RSpec.describe CargoShipments::NotifyDriverCommand do
  include ActiveJob::TestHelper

  let!(:tenant) { create(:tenant, trade_name: 'TransJR') }
  let!(:user) { create(:user, tenant:) }
  let!(:instance) { create(:evolution_instance, tenant:) }
  let!(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let!(:carioca) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', legal_id: nil, driver: create(:driver, tenant:)) }
  let!(:gilson) { create(:employee, tenant:, name: 'GILSON SOUZA', legal_id: nil, driver: create(:driver, tenant:)) }
  let!(:carioca_contact) { create(:copilot_contact, tenant:, profile_type: 'driver', driver: carioca.driver, phone: '44999990001') }
  let!(:gilson_contact) { create(:copilot_contact, tenant:, profile_type: 'driver', employee: gilson, phone: '44999990002') }
  let!(:shipment) do
    create(:cargo_shipment, tenant:, origin_city: maringa, customer_name: 'GERDAU', destination_city: nil, destination_state: 'SP',
                            loading_on: Date.new(2026, 12, 15), weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00,
                            notes: 'Retirar na Alameda')
  end

  around do |example|
    travel_to(Time.zone.local(2026, 12, 14, 9)) { PaperTrail.request(whodunnit: user.id) { example.run } }
  end

  def messages
    clear_enqueued_jobs
    yield
    enqueued_jobs.select { |job| job['job_class'] == 'Whatsapp::SendMessageJob' }
      .map { |job| ActiveJob::Arguments.deserialize(job['arguments']).first.values_at(:phone, :text, :tenant_id) }
  end

  it 'sends the whole load to the forwarded driver without the freight' do
    sent = messages { shipment.update!(employee: carioca, plate: 'RHJ4E07', trailer_plate: 'BBB2B22', delivery_on: Date.new(2026, 12, 16), delivery_time: '07:00') }

    expect(sent).to eq([['+5544999990001', <<~TEXT.chomp, tenant.id]])
      *TransJR*: uma carga foi programada para você.

      *Cliente tomador:* GERDAU
      *Data de carregamento:* 15/12/2026
      *Origem:* Maringá - PR
      *Destino:* SP
      *Entrega:* 16/12/2026 07h00
      *Toneladas:* 30 t
      *Placa do cavalo:* RHJ4E07
      *Placa da carreta:* BBB2B22
      *Observações:* Retirar na Alameda

      Em caso de dúvida, fale com a programação.
    TEXT
  end

  it 'does not notify anyone of an open shipment or of one forwarded to a third party' do
    expect(messages { shipment.update!(destination_city: 'Santos') }).to eq([])
    expect(messages { shipment.update!(forwarding_note: 'AMARAL BIGOLIN') }).to eq([])
  end

  context 'when the shipment is forwarded' do
    before { shipment.update!(employee: carioca, plate: 'RHJ4E07') }

    it 'tells the driver what changed' do
      sent = messages { shipment.update!(destination_city: 'Santos', loading_on: Date.new(2026, 12, 17)) }

      expect(sent.sole.second).to start_with('*TransJR*: a sua carga mudou.')
      expect(sent.sole.second).to include('Cidade de destino: de não informado para Santos', 'Data de carregamento: de 15/12/2026 para 17/12/2026',
                                          '*Destino:* Santos - SP')
    end

    it 'tells the driver when the trailer changes' do
      expect(messages { shipment.update!(trailer_plate: 'BBB2B22') }.sole.second).to include('Placa da carreta: de não informado para BBB2B22')
    end

    it 'tells the driver when the sender and the recipient change' do
      sent = messages { shipment.update!(sender_name: 'USINA MARINGÁ', recipient_name: 'CONSTRUTORA MINAS') }

      expect(sent.sole.second).to include('Remetente: de não informado para USINA MARINGÁ', 'Destinatário: de não informado para CONSTRUTORA MINAS',
                                          "*Remetente:* USINA MARINGÁ\n*Destinatário:* CONSTRUTORA MINAS")
    end

    it 'does not notify a change that is not of the interest of the driver nor reveals the freight' do
      expect(messages { shipment.update!(freight_rate_cents: 120_00, prioritized: true, negotiator: gilson, axles: [6]) }).to eq([])
      expect(messages { shipment.update!(weight_tons: 32) }.sole.second).not_to match(/frete|R\$/i)
    end

    it 'never tells the driver the reason of the change or of the cancellation' do
      reason = { reason_type: 'no_vehicle', reason_note: 'Sem sider' }
      sent = messages { shipment.update_with_reason!({ loading_on: Date.new(2026, 12, 17) }, **reason) } + messages { shipment.validate_cancel(**reason) }

      expect(sent.size).to eq(2)
      expect(sent.map(&:second).join).not_to match(/sider|veículo da JR|motivo/i)
    end

    it 'warns both drivers when the driver is replaced' do
      sent = messages { shipment.update!(employee: gilson, plate: 'BBB2B22') }

      expect(sent.map(&:first)).to eq(['+5544999990001', '+5544999990002'])
      expect(sent.first.second).to start_with('*TransJR*: esta carga não está mais programada para você.')
      expect(sent.first.second).not_to include('BBB2B22')
      expect(sent.second.second).to start_with('*TransJR*: uma carga foi programada para você.')
    end

    it 'warns the driver of the cancellation and of the reopening, but not of the changes in between' do
      expect(messages { shipment.validate_cancel(reason_type: 'customer_request') }.sole.second).to start_with('*TransJR*: a sua carga foi cancelada.')
      expect(messages { shipment.update!(weight_tons: 10) }).to eq([])
      expect(messages { shipment.validate_reopen }.sole.second).to start_with('*TransJR*: a sua carga foi reaberta')
    end

    it 'does not notify the correction of a finished shipment' do
      travel_to Time.zone.local(2026, 12, 18, 9)
      expect(messages { shipment.update!(weight_tons: 31) }.size).to eq(1)

      travel_to Time.zone.local(2026, 12, 19, 9)
      expect(messages { shipment.update!(weight_tons: 32) }).to eq([])
    end

    it 'does not notify a change made without a signed-in user' do
      PaperTrail.request(whodunnit: nil) { expect(messages { shipment.update!(weight_tons: 31) }).to eq([]) }
    end

    it 'does not notify a change that was rolled back' do
      sent = messages do
        CargoShipment.transaction(requires_new: true) do
          shipment.update!(weight_tons: 31)
          raise ActiveRecord::Rollback
        end
      end

      expect(sent).to eq([])
    end

    it 'does not notify a driver without an active contact' do
      carioca_contact.update!(activated: false)

      expect(messages { shipment.update!(weight_tons: 31) }).to eq([])
      expect(shipment).to be_driver_unreachable
    end

    it 'does not notify while the WhatsApp of the tenant is not ready' do
      instance.update!(instance_token: nil)

      expect(messages { shipment.update!(weight_tons: 31) }).to eq([])
      expect(shipment).to be_driver_unreachable
    end
  end

  context 'when the driver has no contact and there are contacts of other people' do
    let!(:other_tenant) { create(:tenant) }
    let!(:without_driver) { create(:employee, tenant:, name: 'SEM CADASTRO', legal_id: nil) }
    let!(:administrative) { create(:copilot_contact, tenant:, phone: '44999990003') }
    let!(:stranger) { create(:copilot_contact, tenant: other_tenant, phone: '44999990004') }

    it 'never reaches them' do
      expect(messages { shipment.update!(employee: without_driver, plate: 'RHJ4E07') }).to eq([])
    end
  end
end
