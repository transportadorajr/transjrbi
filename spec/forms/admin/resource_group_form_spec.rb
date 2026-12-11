require 'rails_helper'

RSpec.describe Admin::ResourceGroupForm do
  describe '#save' do
    let!(:freights) { create(:resource, name: 'Fretes', slug: 'freights') }
    let!(:trips) { create(:resource, name: 'Viagens', slug: 'trips') }

    it 'creates a group with the chosen resources' do
      form = described_class.new(name: ' Operação ', resource_ids: ['', freights.id.to_s, trips.id.to_s])

      expect { expect(form.save).to be(true) }.to change(ResourceGroup, :count).by(1)

      group = ResourceGroup.last
      expect(group.name).to eq('Operação')
      expect(group.resources).to contain_exactly(freights, trips)
    end

    it 'rejects a group without a name' do
      form = described_class.new(name: '', resource_ids: [freights.id])

      expect { expect(form.save).to be_falsey }.not_to change(ResourceGroup, :count)
      expect(form.errors[:name]).to be_present
      expect(freights.reload.resource_group).to be_nil
    end

    context 'when the name is already taken' do
      let!(:existing_group) { create(:resource_group, name: 'Operação') }

      it 'rejects the duplicated name' do
        form = described_class.new(name: 'Operação')

        expect { expect(form.save).to be_falsey }.not_to change(ResourceGroup, :count)
        expect(form.errors[:name]).to eq(['já está em uso por outro grupo'])
      end

      it 'accepts the same name when editing the group itself' do
        form = described_class.for_resource_group(existing_group)

        expect(form.save).to be(true)
      end
    end

    context 'when editing a group' do
      let!(:group) { create(:resource_group, name: 'Operação') }
      let!(:other_group) { create(:resource_group, name: 'Relatórios') }
      let!(:reports) { create(:resource, name: 'Relatórios', slug: 'reports', resource_group: other_group) }

      before { freights.update!(resource_group: group) }

      it 'removes the resources left out and moves the ones taken from another group' do
        form = described_class.for_resource_group(group)
        form.assign_attributes(name: 'Operação', resource_ids: [trips.id.to_s, reports.id.to_s])

        expect(form.save).to be(true)

        expect(freights.reload.resource_group).to be_nil
        expect(trips.reload.resource_group).to eq(group)
        expect(reports.reload.resource_group).to eq(group)
        expect(other_group.resources.reload).to be_empty
      end

      it 'loads the current resources of the group' do
        expect(described_class.for_resource_group(group).resource_ids).to eq([freights.id])
      end
    end
  end
end
