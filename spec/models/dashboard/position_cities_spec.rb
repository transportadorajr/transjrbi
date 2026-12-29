require 'rails_helper'

RSpec.describe Dashboard::PositionCities do
  let!(:tenant) { create(:tenant) }
  let!(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }

  it 'finds the registered city by the name the tracker sends without the accented letters' do
    addresses = ['Rua A, MARING - PR', 'Rua A, MARING - SP', 'Rua A, Curitiba - PR', 'BR-376']

    expect(addresses.map { |address| described_class.new(tenant).for(build(:vehicle_position, address:)) }).to eq(['Maringá', 'MARING', 'Curitiba', nil])
    expect(described_class.new(tenant).for(nil)).to be_nil
  end
end
