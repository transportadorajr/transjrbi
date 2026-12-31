require 'rails_helper'

RSpec.describe Evolution::AccountForm do
  let(:tenant) { create(:tenant) }
  let(:form) { described_class.for_tenant(tenant) }

  describe '#save' do
    context 'without an account' do
      it 'creates the account and its default number' do
        form.assign_attributes(url: ' https://whatsapp.example.test/ ', api_key: ' global-key ')

        expect { expect(form.save).to be(true) }.to change(Evolution::Account, :count).by(1).and change(Evolution::Instance, :count).by(1)
        expect(tenant.reload.evolution_account).to have_attributes(url: 'https://whatsapp.example.test', api_key: 'global-key')
        expect(Evolution::Instance.default_for(tenant)).to have_attributes(instance_name: 'copiloto-jr', mode_type: 'copilot', instance_token: nil)
      end

      it 'requires the url and the global key' do
        expect(form.save).to be_falsey
        expect(form.errors.full_messages)
          .to contain_exactly('URL da Evolution API não pode ficar em branco', 'Chave global da API não pode ficar em branco')
      end

      it 'refuses an invalid url' do
        form.assign_attributes(url: 'evolution', api_key: 'global-key')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['URL da Evolution API não é válido'])
      end
    end

    context 'with a connected account' do
      let!(:instance) do
        create(:evolution_instance, tenant:, connection_status_type: :open, connection_changed_at: 1.day.ago, connection_reported_at: 1.day.ago)
      end

      it 'keeps the secrets left blank and the connection of the instance' do
        form.assign_attributes(url: 'https://other.example.test', api_key: '', instance_token: '')

        expect { expect(form.save).to be(true) }.not_to change { [Evolution::Account.count, Evolution::Instance.count] }
        expect(tenant.reload.evolution_account).to have_attributes(url: 'https://other.example.test', api_key: 'global-api-key')
        expect(instance.reload).to have_attributes(instance_token: 'instance-token', webhook_token: 'webhook-token', connection_status_type: 'open')
      end

      it 'forgets the token and the connection of the previous instance when the name changes' do
        form.assign_attributes(instance_name: 'homologacao')

        expect(form.save).to be(true)
        expect(instance.reload).to have_attributes(instance_name: 'homologacao', instance_token: nil, webhook_token: 'webhook-token',
                                                   connection_status_type: nil, connection_changed_at: nil, connection_reported_at: nil)
      end

      it 'saves the token informed for another instance' do
        form.assign_attributes(instance_name: 'homologacao', instance_token: 'other-token')

        expect(form.save).to be(true)
        expect(instance.reload).to have_attributes(instance_name: 'homologacao', instance_token: 'other-token')
      end
    end
  end
end
