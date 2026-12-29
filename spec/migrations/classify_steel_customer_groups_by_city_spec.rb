require 'rails_helper'
require Rails.root.join('db/migrate/20261229220523_classify_steel_customer_groups_by_city')

RSpec.describe ClassifySteelCustomerGroupsByCity do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  context 'with the steel groups and another one' do
    let!(:tenant) { create(:tenant) }
    let!(:classified_at) { Time.zone.local(2026, 12, 1, 8) }
    let!(:arcelor) { create(:customer_group, tenant:, name: 'ARCELOR') }
    let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU', classified_by_city_at: classified_at) }
    let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
    let!(:indemil) { create(:customer_group, tenant:, name: 'INDEMIL') }

    it 'classifies only the steel groups by city and keeps the date of the classified ones' do
      migration.up

      expect(CustomerGroup.classified_by_city).to contain_exactly(arcelor, gerdau, usiminas)
      expect(gerdau.reload.classified_by_city_at).to eq(classified_at)
      expect(indemil.reload).not_to be_classified_by_city
    end
  end
end
