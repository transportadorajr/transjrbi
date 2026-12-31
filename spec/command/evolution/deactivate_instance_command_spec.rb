require 'rails_helper'

RSpec.describe Evolution::DeactivateInstanceCommand do
  let(:logout_url) { 'https://whatsapp.example.test/instance/logout/financeiro' }

  context 'with a connected number' do
    let!(:default_instance) { create(:evolution_instance) }
    let!(:instance) do
      create(:evolution_instance, :team, tenant: default_instance.tenant, connection_status_type: :open, health_failed_at: 1.hour.ago, health_notified_at: 1.hour.ago)
    end
    let!(:message) { create(:whatsapp_message, tenant: instance.tenant, evolution_instance: instance) }

    it 'ends the session and keeps the messages and the tokens' do
      stub_request(:delete, logout_url).to_return(body: { status: 'SUCCESS' }.to_json)

      expect(described_class.call(instance)).to eq(instance)
      expect(instance.reload).to have_attributes(activated?: false, connection_status_type: 'closed', instance_token: 'team-token',
                                                 health_failed_at: nil, health_notified_at: nil)
      expect(message.reload.evolution_instance).to eq(instance)
      expect(WebMock).to have_requested(:delete, logout_url).once
    end

    it 'keeps the number active when the session cannot be ended' do
      stub_request(:delete, logout_url).to_return(status: 503)

      expect { described_class.call(instance) }.to raise_error(Whatsapp::UnavailableError)
      expect(instance.reload).to be_activated.and be_connection_open
    end

    it 'refuses the default number without calling the API' do
      expect(described_class.call(default_instance)).to be_nil
      expect(default_instance.errors.full_messages).to eq(['O número padrão não pode ser desativado. Antes, escolha outro número padrão.'])
      expect(default_instance.reload).to be_activated
      expect(WebMock).not_to have_requested(:any, /whatsapp\.example\.test/)
    end
  end

  context 'with a number never connected' do
    let!(:instance) { create(:evolution_instance, :team, instance_token: nil) }

    it 'deactivates it without calling the API' do
      expect(described_class.call(instance)).to eq(instance)
      expect(instance.reload).not_to be_activated
    end
  end
end
