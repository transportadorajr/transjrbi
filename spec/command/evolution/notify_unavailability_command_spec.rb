require 'rails_helper'

RSpec.describe Evolution::NotifyUnavailabilityCommand do
  let!(:tenant) { create(:tenant, trade_name: 'TransJR') }
  let!(:instance) { create(:evolution_instance, tenant:, health_failed_at: Time.zone.local(2026, 12, 23, 10)) }

  before { allow(Discord::NotifyErrorCommand).to receive(:call) }

  it 'notifies Discord since when and why the API is failing' do
    allow(Discord).to receive(:enabled?).and_return(true)

    failure = described_class.call(instance, reason: 'HTTP 502.')

    expect(failure).to be_a(Evolution::UnhealthyError)
    expect(failure.message).to start_with('A Evolution API do número Copiloto JR (instância copiloto-jr) da TransJR não responde como esperado desde')
      .and include('10:00').and end_with('HTTP 502.')
    expect(Discord::NotifyErrorCommand).to have_received(:call)
      .with(failure, handled: false, context: { tenant_id: tenant.id }, source: 'evolution.health')
  end

  it 'only logs when Discord is disabled' do
    described_class.call(instance, reason: 'HTTP 502.')

    expect(Discord::NotifyErrorCommand).not_to have_received(:call)
  end
end
