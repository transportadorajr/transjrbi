require 'rails_helper'

RSpec.describe Evolution::ChangeDefaultInstanceCommand do
  let!(:tenant) { create(:tenant) }
  let!(:default_instance) { create(:evolution_instance, tenant:) }
  let!(:other_tenant_instance) { create(:evolution_instance) }

  context 'with another number answered by the Copiloto' do
    let!(:instance) { create(:evolution_instance, :team, tenant:, mode_type: :copilot) }

    it 'makes it the only default number of the tenant' do
      2.times { expect(described_class.call(instance)).to eq(instance) }

      expect(tenant.evolution_instances.default).to contain_exactly(instance)
      expect(default_instance.reload).to be_activated.and be_mode_copilot
      expect(other_tenant_instance.reload).to be_default
    end
  end

  context 'with a number that cannot be the default one' do
    let!(:team_instance) { create(:evolution_instance, :team, tenant:) }
    let!(:inactive_instance) { create(:evolution_instance, :team, tenant:, instance_name: 'fiscal', mode_type: :copilot, activated_at: nil) }

    it 'keeps the current one' do
      [team_instance, inactive_instance].each do |instance|
        expect(described_class.call(instance)).to be_nil
        expect(instance.errors.full_messages).to eq(['Só um número ativo no modo Copiloto pode ser o padrão.'])
      end
      expect(tenant.evolution_instances.default).to contain_exactly(default_instance)
    end
  end
end
