require 'rails_helper'

RSpec.describe Dashboard::PlateTruckGroups do
  let!(:tenant) { create(:tenant) }
  let!(:rodotrem) { create(:truck_group, tenant:) }
  let!(:ls) { create(:truck_group, :ls, tenant:, plates: %w[RHJ4E07]) }
  let!(:document) { create(:atua_transport_document, tenant:, plate: 'BBB1B01', axles: 9) }
  let(:groups) { described_class.new(tenant:, plates: ['RHJ4E07', 'BBB1B01', 'CCC1C01', nil]) }

  it 'uses the plate of the group and then the axles of the last document' do
    expect(['RHJ4E07', 'BBB1B01', 'CCC1C01', nil].map { |plate| groups.for(plate) }).to eq([ls, rodotrem, nil, nil])
  end

  it 'uses the axles when the truck has already left the group of its plate' do
    create(:atua_transport_document, tenant:, plate: 'RHJ4E07', axles: 9)
    ls.plate_periods.sole.update!(ended_on: Date.yesterday)

    expect(groups.for('RHJ4E07')).to eq(rodotrem)
  end
end
