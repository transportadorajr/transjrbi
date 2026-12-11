require 'rails_helper'

RSpec.describe ResourceGroup do
  describe 'validations' do
    it 'requires a name' do
      group = described_class.new(name: '')

      expect(group).not_to be_valid
      expect(group.errors[:name]).to be_present
    end

    it 'does not accept a duplicated name' do
      create(:resource_group, name: 'Cadastros')

      expect(described_class.new(name: 'Cadastros')).not_to be_valid
    end
  end

  describe '.by_name' do
    let!(:operation) { create(:resource_group, name: 'Operação') }
    let!(:analysis) { create(:resource_group, name: 'Análises') }

    it 'filters by a partial name ignoring the case' do
      expect(described_class.by_name('OPERA')).to eq([operation])
    end
  end

  describe '#destroy' do
    let!(:group) { create(:resource_group) }
    let!(:resource) { create(:resource, resource_group: group) }

    it 'keeps the resources without a group' do
      expect { group.destroy! }.not_to change(Resource, :count)

      expect(resource.reload.resource_group).to be_nil
    end
  end

  describe '.arrange' do
    let!(:group) { create(:resource_group, name: 'Cadastros') }
    let!(:drivers) { create(:resource, name: 'Motoristas', slug: 'drivers_registry', resource_group: group) }
    let!(:holidays) { create(:resource, name: 'Feriados', slug: 'holidays_registry') }
    let!(:user) { create(:user) }
    let!(:drivers_access) { create(:access, user:, resource: drivers) }
    let!(:holidays_access) { create(:access, user:, resource: holidays) }

    it 'groups any record by the group of its resource' do
      expect(described_class.arrange(user.accesses.preload(resource: :resource_group), &:resource)).to eq(
        [[group, [drivers_access]], [nil, [holidays_access]]],
      )
    end
  end
end
