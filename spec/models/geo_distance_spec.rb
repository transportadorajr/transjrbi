require 'rails_helper'

RSpec.describe GeoDistance do
  let(:point) { Struct.new(:latitude, :longitude) }

  it 'measures the distance between two points in km' do
    expect(described_class.km(point.new(-23.5505, -46.6333), point.new(-22.9068, -43.1729))).to be_within(2).of(361)
    expect(described_class.km(point.new(-19.47, -42.53), point.new(-19.47, -42.53))).to eq(0)
  end
end
