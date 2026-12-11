require 'rails_helper'

RSpec.describe Resource do
  describe '#translated_name' do
    context 'when the slug has a translation' do
      let!(:resource) { create(:resource, name: 'Nome Salvo', slug: 'users') }

      it 'prefers the translation of the slug' do
        expect(resource.translated_name).to eq('Usuários')
      end
    end

    context 'when the slug has no translation' do
      let!(:resource) { create(:resource, name: 'Nome Salvo', slug: 'unknown_resource') }

      it 'falls back to the stored name' do
        expect(resource.translated_name).to eq('Nome Salvo')
      end
    end
  end

  describe '.grouped' do
    let!(:registrations) { create(:resource_group, name: 'Cadastros') }
    let!(:dashboards) { create(:resource_group, name: 'Painéis') }
    let!(:goals) { create(:resource, name: 'Painel de metas', slug: 'goals_panel', resource_group: dashboards) }
    let!(:drivers) { create(:resource, name: 'Motoristas', slug: 'drivers_registry', resource_group: registrations) }
    let!(:customers) { create(:resource, name: 'Clientes', slug: 'customers_registry', resource_group: registrations) }
    let!(:holidays) { create(:resource, name: 'Feriados', slug: 'holidays_registry') }

    it 'groups the resources by group name and leaves the ungrouped ones last' do
      expect(described_class.grouped).to eq(
        [
          [registrations, [customers, drivers]],
          [dashboards, [goals]],
          [nil, [holidays]],
        ],
      )
    end
  end

  describe 'scopes' do
    let!(:users_resource) { create(:resource, name: 'Usuários', slug: 'users') }
    let!(:freight_resource) { create(:resource, name: 'Fretes', slug: 'freights') }

    it 'filters by a partial name' do
      expect(described_class.by_name('fret')).to eq([freight_resource])
    end

    it 'filters by group' do
      group = create(:resource_group)
      freight_resource.update!(resource_group: group)

      expect(described_class.by_resource_group(group.id)).to eq([freight_resource])
    end

    it 'filters by a partial slug' do
      expect(described_class.by_slug('use')).to eq([users_resource])
    end
  end

  describe '#destroy' do
    let!(:resource) { create(:resource, slug: 'freights') }

    context 'when a user has an access to it' do
      before { create(:access, resource:) }

      it 'keeps the resource and explains why' do
        expect(resource.destroy).to be(false)
        expect(resource.errors.full_messages).to eq(['Não é possível excluir um recurso com permissões vinculadas a usuários.'])
        expect(described_class.exists?(resource.id)).to be(true)
      end
    end
  end
end
