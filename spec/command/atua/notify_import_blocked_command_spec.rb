require 'rails_helper'

RSpec.describe Atua::NotifyImportBlockedCommand do
  let!(:tenant) { create(:tenant, trade_name: 'TransJR') }
  let(:error) { Atua::DeviceVerificationError.new('A Atua pediu o código.') }

  before do
    allow(Discord::NotifyErrorCommand).to receive(:call)
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
  end

  context 'when Discord is enabled' do
    before { allow(Discord).to receive(:enabled?).and_return(true) }

    it 'notifies the reason of the blocked imports' do
      blocked = described_class.call(tenant.id, error:)

      expect(blocked).to be_a(Atua::ImportBlockedError)
      expect(blocked.message).to eq('As importações da Atua da TransJR estão paradas e precisam de uma ação: A Atua pediu o código.')
      expect(Discord::NotifyErrorCommand).to have_received(:call)
        .with(blocked, handled: false, context: { tenant_id: tenant.id }, source: 'atua.import_report')
    end

    it 'notifies the same reason of a tenant once an hour' do
      2.times { described_class.call(tenant.id, error:) }
      expect(Discord::NotifyErrorCommand).to have_received(:call).once

      travel_to(61.minutes.from_now) { described_class.call(tenant.id, error:) }
      expect(Discord::NotifyErrorCommand).to have_received(:call).twice
    end

    it 'notifies another tenant or another reason' do
      described_class.call(tenant.id, error:)
      described_class.call(create(:tenant).id, error:)
      described_class.call(tenant.id, error: Atua::LayoutError.new('Faltam colunas'))

      expect(Discord::NotifyErrorCommand).to have_received(:call).exactly(3).times
    end
  end

  context 'when Discord is disabled' do
    before { allow(Discord).to receive(:enabled?).and_return(false) }

    it 'does not notify' do
      expect(described_class.call(tenant.id, error:)).to be_nil
      expect(Discord::NotifyErrorCommand).not_to have_received(:call)
    end
  end
end
