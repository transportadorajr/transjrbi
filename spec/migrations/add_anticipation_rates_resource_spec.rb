require 'rails_helper'
require Rails.root.join('db/migrate/20261229142538_add_anticipation_rates_resource')

RSpec.describe AddAnticipationRatesResource do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  context 'without the anticipation rates resource' do
    it 'creates the writable anticipation rates resource' do
      expect { migration.up }.to change(Resource, :count).by(1)

      expect(Resource.pluck(:slug, :name, :writable)).to eq([['anticipation_rates', 'Taxas de antecipação', true]])
    end

    it 'can run again without duplicating the resource' do
      migration.up

      expect { migration.up }.not_to change(Resource, :count)
    end
  end

  context 'when rolling back with permissions' do
    let!(:operator) { create(:user) }

    before do
      migration.up
      create(:access, user: operator, tenant: operator.tenant, resource: Resource.find_by!(slug: 'anticipation_rates'), reads: true)
    end

    it 'keeps the resource' do
      expect { migration.down }.not_to change(Resource, :count)
    end
  end
end
