require 'rails_helper'

RSpec.describe Evolution::NotifyDisconnectionCommand do
  let!(:tenant) { create(:tenant, trade_name: 'TransJR') }

  before { allow(Discord::NotifyErrorCommand).to receive(:call) }

  context 'with a closed connection' do
    let!(:instance) { create(:evolution_instance, tenant:, connection_status_type: :closed) }

    it 'notifies Discord with the reason' do
      allow(Discord).to receive(:enabled?).and_return(true)

      failure = described_class.call(instance, reason: '401')

      expect(failure).to be_a(Evolution::DisconnectedError)
      expect(failure.message).to eq(
        'O WhatsApp do número Copiloto JR (instância copiloto-jr) da TransJR foi desconectado (motivo 401) e não volta sozinho: leia o QR Code de novo.',
      )
      expect(Discord::NotifyErrorCommand).to have_received(:call)
        .with(failure, handled: false, context: { tenant_id: tenant.id }, source: 'evolution.connection')
    end

    it 'only logs when Discord is disabled' do
      described_class.call(instance)

      expect(Discord::NotifyErrorCommand).not_to have_received(:call)
    end
  end

  context 'with a connection still reconnecting' do
    let!(:instance) { create(:evolution_instance, tenant:, connection_status_type: :connecting, connection_lost_at: Time.zone.local(2026, 12, 21, 10)) }

    it 'tells since when it is down' do
      expect(described_class.call(instance).message).to include('caiu em').and include('10:00').and include('ainda não conseguiu reconectar')
    end
  end
end
