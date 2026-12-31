require 'rails_helper'

RSpec.describe Evolution::Instance do
  it 'is answered only by the team unless the Copiloto is chosen' do
    expect(described_class.new).to be_mode_team.and be_activated
  end

  describe 'validations' do
    let!(:instance) { create(:evolution_instance) }

    it 'allows several numbers in a tenant, each one with its own instance name' do
      expect(build(:evolution_instance, :team, tenant: instance.tenant)).to be_valid
      expect(build(:evolution_instance, :team, tenant: instance.tenant, instance_name: 'copiloto-jr')).not_to be_valid
      expect(build(:evolution_instance)).to be_valid
    end

    it 'allows a single default number per tenant, always answered by the Copiloto' do
      expect(build(:evolution_instance, tenant: instance.tenant, instance_name: 'other')).not_to be_valid
      expect(build(:evolution_instance, mode_type: :team)).not_to be_valid
      expect(build(:evolution_instance, activated_at: nil)).not_to be_valid
    end
  end

  it 'summarizes the situation from the recorded connection' do
    situations = [{ connection_status_type: :open }, { connection_status_type: :connecting }, { connection_status_type: :connecting, connection_lost_at: Time.current },
                  { connection_status_type: :closed }, {}, { connection_status_type: :open, health_notified_at: Time.current },
                  { connection_status_type: :closed, activated_at: nil }].map { |attributes| build(:evolution_instance, :team, **attributes).situation }

    expect(situations).to eq(%i[open waiting reconnecting closed closed failed inactive])
  end

  it 'translates the modes' do
    expect(described_class.mode_types.keys.map { |key| I18n.t("enums.evolution/instance.mode_type.#{key}") }).to eq(['Copiloto', 'Só equipe'])
  end

  describe '.default_for' do
    let!(:tenant) { create(:tenant) }
    let!(:team_instance) { create(:evolution_instance, :team, tenant:) }
    let!(:instance) { create(:evolution_instance, tenant:) }
    let!(:other_tenant) { create(:tenant) }

    it 'finds the default number of the tenant' do
      expect(described_class.default_for(tenant)).to eq(instance)
      expect(described_class.default_for(other_tenant)).to be_nil
      expect(described_class.default_for(nil)).to be_nil
      expect(described_class.default).to contain_exactly(instance)
      expect(described_class.not_default).to contain_exactly(team_instance)
    end

    it 'builds the default number, answered by the Copiloto, when there is none' do
      expect(described_class.find_or_build_default(tenant)).to eq(instance)
      expect(described_class.find_or_build_default(other_tenant))
        .to be_new_record.and have_attributes(tenant: other_tenant, name: 'Copiloto JR', instance_name: 'copiloto-jr', mode_type: 'copilot', default_at: be_present)
    end
  end

  describe '.for_webhook' do
    let!(:instance) { create(:evolution_instance) }
    let!(:other_instance) { create(:evolution_instance, webhook_token: 'other-token') }
    let!(:team_instance) { create(:evolution_instance, :team, tenant: instance.tenant) }

    it 'finds the number of the token and the instance' do
      expect(described_class.for_webhook('other-token', instance_name: 'copiloto-jr')).to eq(other_instance)
      expect(described_class.for_webhook('team-webhook-token', instance_name: 'financeiro')).to eq(team_instance)
      expect(described_class.for_webhook('webhook-token', instance_name: 'financeiro')).to be_nil
      expect(described_class.for_webhook('wrong-token', instance_name: 'copiloto-jr')).to be_nil
      expect(described_class.for_webhook('', instance_name: 'copiloto-jr')).to be_nil
    end
  end

  describe 'encryption' do
    let!(:instance) { create(:evolution_instance) }

    it 'encrypts the tokens' do
      stored = described_class.connection.select_one("SELECT instance_token, webhook_token FROM evolution_instances WHERE id = #{instance.id}")

      expect(stored.values).to all(be_present)
      expect(stored.values.join).not_to match(/instance-token|webhook-token/)
      expect(instance.reload).to have_attributes(instance_token: 'instance-token', webhook_token: 'webhook-token')
    end
  end

  describe 'readiness of a tenant' do
    let!(:ready_tenant) { create(:tenant) }
    let!(:other_tenant) { create(:tenant) }
    let!(:instance) { create(:evolution_instance, tenant: ready_tenant, connection_status_type: 'connecting') }
    let!(:team_instance) { create(:evolution_instance, :team, tenant: ready_tenant, connection_status_type: 'open') }

    it 'is ready only with the account and the token of the default number' do
      expect(described_class.ready?(ready_tenant)).to be(true)
      expect(described_class.ready?(other_tenant)).to be(false)

      instance.update!(instance_token: nil)
      expect(described_class.ready?(ready_tenant)).to be(false)
    end

    it 'is disconnected without the default number or when its connection is closed' do
      expect(described_class.disconnected?(ready_tenant)).to be(false)
      expect(described_class.disconnected?(other_tenant)).to be(true)

      instance.update!(connection_status_type: 'closed')
      expect(described_class.disconnected?(ready_tenant)).to be(true)
    end
  end
end
