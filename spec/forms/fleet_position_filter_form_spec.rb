require 'rails_helper'

RSpec.describe FleetPositionFilterForm do
  let(:row_class) { Struct.new(:plate, :driver_name, :with_shipment, :situation, :macro_region, :truck_group) { alias_method :with_shipment?, :with_shipment } }
  let(:region) { build_stubbed(:macro_region) }
  let(:truck_group) { build_stubbed(:truck_group) }
  let(:joao) { row_class.new('RHJ4E07', 'JOÃO FELIX', true, :on_trip, region, truck_group) }
  let(:unknown) { row_class.new('BBB1B01', nil, false, :at_base, nil, nil) }

  def filtered(**attributes)
    described_class.new(**attributes).apply([joao, unknown])
  end

  it 'searches by driver, without accents, and by plate, with or without the dash' do
    expect(filtered(search: 'joao')).to eq([joao])
    expect(filtered(search: 'bbb-1b01')).to eq([unknown])
    expect(filtered(search: 'outro')).to eq([])
  end

  it 'filters by shipment, situation, region and truck group' do
    expect(filtered(shipment: 'without')).to eq([unknown])
    expect(filtered(shipment: 'with')).to eq([joao])
    expect(filtered(situation: 'at_base')).to eq([unknown])
    expect(filtered(macro_region_id: region.id)).to eq([joao])
    expect(filtered(truck_group_id: truck_group.id)).to eq([joao])
  end

  it 'keeps every truck without a filter or with an unknown value' do
    expect(filtered).to eq([joao, unknown])
    expect(filtered(search: '', shipment: 'x', situation: 'x', macro_region_id: '', truck_group_id: '')).to eq([joao, unknown])
  end
end
