require 'rails_helper'

RSpec.describe Evolution::UpdateConnectionJob do
  let!(:instance) { create(:evolution_instance) }

  context 'with another number of the tenant' do
    let!(:team_instance) { create(:evolution_instance, :team, tenant: instance.tenant) }

    it 'updates only the connection of the number of the event' do
      described_class.perform_now(team_instance, { 'data' => { 'state' => 'open' }, 'instanceId' => team_instance.id })

      expect(team_instance.reload).to be_connection_open
      expect(instance.reload.connection_status_type).to be_nil
    end

    it 'updates the number of the event enqueued with the account by the previous version' do
      described_class.perform_now(instance.account, { 'data' => { 'state' => 'open' }, 'instanceId' => team_instance.id })

      expect(team_instance.reload).to be_connection_open
      expect(instance.reload.connection_status_type).to be_nil
    end
  end

  context 'with an account and a number of another tenant' do
    let!(:other_instance) { create(:evolution_instance) }

    it 'changes no number' do
      described_class.perform_now(instance.account, { 'data' => { 'state' => 'open' }, 'instanceId' => other_instance.id })

      expect([instance, other_instance].map { |record| record.reload.connection_status_type }).to eq([nil, nil])
    end
  end
end
