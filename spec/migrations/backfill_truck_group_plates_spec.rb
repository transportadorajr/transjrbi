require 'rails_helper'
require Rails.root.join('db/migrate/20261229121908_backfill_truck_group_plates')

RSpec.describe BackfillTruckGroupPlates do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:utinga) { create(:truck_group, :utinga) }

  before do
    create(:truck_group, tenant: utinga.tenant)
    TruckGroupPlate.delete_all
  end

  it 'copies the listed plates without dates and can run again' do
    expect { 2.times { migration.up } }.to change(TruckGroupPlate, :count).by(2)

    expect(TruckGroupPlate.order(:plate).pluck(:truck_group_id, :plate, :started_on, :ended_on))
      .to eq([[utinga.id, 'BAV5A04', nil, nil], [utinga.id, 'EVO8C24', nil, nil]])
  end
end
