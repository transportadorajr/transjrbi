require 'rails_helper'

RSpec.describe Evolution::CheckHealthJob do
  context 'with numbers of several tenants' do
    let!(:broken) { create(:evolution_instance) }
    let!(:healthy) { create(:evolution_instance) }
    let!(:without_instance) { create(:evolution_instance, instance_token: nil) }

    it 'checks every instance even when one of them raises' do
      allow(Evolution::CheckHealthCommand).to receive(:call)
      allow(Evolution::CheckHealthCommand).to receive(:call).with(broken).and_raise(StandardError)
      allow(Rails.error).to receive(:report)

      described_class.perform_now

      expect(Evolution::CheckHealthCommand).to have_received(:call).with(healthy)
      expect(Evolution::CheckHealthCommand).not_to have_received(:call).with(without_instance)
      expect(Rails.error).to have_received(:report)
        .with(an_instance_of(StandardError), hash_including(severity: :error, context: hash_including(tenant_id: broken.tenant_id))).once
    end

    it 'reports a failure of the job itself' do
      error = ActiveRecord::ConnectionNotEstablished.new
      allow(Evolution::Instance).to receive(:activated).and_raise(error)
      allow(Rails.error).to receive(:report)

      expect { described_class.perform_now }.to raise_error(error)
      expect(Rails.error).to have_received(:report).with(error, severity: :error)
    end
  end

  it 'is scheduled every 5 minutes' do
    expect(GoodJob.configuration.cron.fetch(:evolution_health).slice(:cron, :class))
      .to eq(cron: '*/5 * * * * America/Sao_Paulo', class: 'Evolution::CheckHealthJob')
  end
end
