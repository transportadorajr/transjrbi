require 'rails_helper'

RSpec.describe Evolution::InstanceForm do
  let!(:tenant) { create(:tenant) }

  describe 'a new number' do
    let(:form) { described_class.new(tenant:) }

    it 'is answered only by the team unless the Copiloto is chosen' do
      form.assign_attributes(name: ' Recursos  Humanos ')

      expect { expect(form.save).to be(true) }.to change(tenant.evolution_instances, :count).by(1)
      expect(form.instance.reload).to have_attributes(name: 'Recursos Humanos', instance_name: 'recursos-humanos', mode_type: 'team', default_at: nil,
                                                      instance_token: nil, activated?: true)
    end

    it 'requires the name and a known mode' do
      form.assign_attributes(name: ' ', mode_type: '')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('Setor não pode ficar em branco', 'Quem responde não pode ficar em branco')
    end

    it 'refuses an instance name that does not fit in an address' do
      form.assign_attributes(name: 'Financeiro', instance_name: 'financeiro/1')

      expect(form.save).to be_falsey
      expect(form.errors.attribute_names).to eq(%i[instance_name])
    end

    context 'with another number of the same sector' do
      let!(:instance) { create(:evolution_instance, :team, tenant:) }

      it 'generates another instance name' do
        form.assign_attributes(name: 'Financeiro')

        expect(form.save).to be(true)
        expect(form.instance.instance_name).to eq('financeiro-2')
      end

      it 'refuses an instance name already used' do
        form.assign_attributes(name: 'Fiscal', instance_name: 'financeiro')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['Nome da instância já está em uso'])
      end
    end
  end

  describe 'a connected number' do
    let!(:instance) { create(:evolution_instance, :team, tenant:, connection_status_type: :open, connection_changed_at: 1.day.ago) }
    let(:form) { described_class.for_instance(instance) }

    it 'keeps the token and the connection when only the sector and the mode change' do
      form.assign_attributes(name: 'Fiscal', mode_type: 'copilot', instance_name: '', instance_token: '')

      expect(form.save).to be(true)
      expect(instance.reload).to have_attributes(name: 'Fiscal', mode_type: 'copilot', instance_name: 'financeiro', instance_token: 'team-token',
                                                 connection_status_type: 'open')
    end

    it 'forgets the token and the connection of the previous instance when its name changes' do
      form.assign_attributes(instance_name: 'homologacao')

      expect(form.save).to be(true)
      expect(instance.reload).to have_attributes(instance_name: 'homologacao', instance_token: nil, webhook_token: 'team-webhook-token',
                                                 connection_status_type: nil, connection_changed_at: nil)
    end

    it 'saves the token informed for another instance' do
      form.assign_attributes(instance_name: 'homologacao', instance_token: ' other-token ')

      expect(form.save).to be(true)
      expect(instance.reload).to have_attributes(instance_name: 'homologacao', instance_token: 'other-token')
    end
  end

  describe 'the default number' do
    let!(:instance) { create(:evolution_instance, tenant:) }

    it 'cannot be answered only by the team' do
      form = described_class.for_instance(instance)
      form.assign_attributes(mode_type: 'team')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Quem responde do número padrão precisa ser o Copiloto. Antes, escolha outro número padrão.'])
      expect(instance.reload).to be_mode_copilot
    end
  end
end
