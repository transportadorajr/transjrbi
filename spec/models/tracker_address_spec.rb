require 'rails_helper'

RSpec.describe TrackerAddress do
  it 'reads the city and the state at the end of the address' do
    expect(described_class.city_and_state('BR-376, km 180, Mandaguari - PR')).to eq(%w[Mandaguari PR])
    expect(described_class.city_and_state('BR-376')).to be_nil
    expect(described_class.city_and_state(nil)).to be_nil
  end

  it 'recognizes the city with or without the accented letters, in the same state' do
    expect(described_class.in_city?('Rua A, MARING - PR', 'Maringá', 'PR')).to be(true)
    expect(described_class.in_city?('Rua A, Maringa - PR', 'Maringá', 'PR')).to be(true)
    expect(described_class.in_city?('Rua A, Maringa - SP', 'Maringá', 'PR')).to be(false)
    expect(described_class.in_city?(nil, 'Maringá', 'PR')).to be(false)
  end
end
