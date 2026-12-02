require 'rails_helper'

RSpec.describe VehicleComponentChanges::ImportSpreadsheetCommand do
  let(:tenant) { create(:tenant) }
  let(:path) do
    xlsx_file([['PLACA', 'KM NA TROCA', 'DATA TROCA', 'PRÓXIMA TROCA', 'MOTORISTA'],
               ['RHJ4E07', 462_512, '23/11/2026', 502_512, 'PEZÃO'],
               ["BCN1A44\t", 1_275_731, '04/11/2026', 1_335_731, 'CAIQUE'],
               ['IBA9C46', '', '', 40_000, 'FERNANDO']])
  end

  before do
    %w[RHJ4E07 BCN1A44 IBA9C46].each { |plate| create(:atua_vehicle, tenant:, plate:) }
  end

  it 'registers the oil changes read from the columns of the spreadsheet' do
    result = described_class.call(tenant, path)

    expect(result).to have_attributes(created: 2, updated: 0, skipped: 1)
    expect(tenant.vehicle_component_changes.order(:plate).pluck(:plate, :changed_on, :odometer_km, :interval_km)).to eq([
      ['BCN1A44', Date.new(2026, 11, 4), 1_275_731, 60_000],
      ['RHJ4E07', Date.new(2026, 11, 23), 462_512, 40_000],
    ])
  end
end
