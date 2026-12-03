require 'rails_helper'

RSpec.describe Atua::MapFleetVehiclesCommand do
  let(:tenant) { build(:tenant) }
  let(:spreadsheet) { read_atua_fixture(:fleet_vehicles) }

  describe '.call' do
    it 'maps the code, the plate and the last odometer of each tractor' do
      expect(described_class.call(tenant, spreadsheet)).to eq(
        [
          { code: 812, plate: 'RHJ4E07', odometer_km: 462_345 },
          { code: 815, plate: 'QPB3A90', odometer_km: 1 },
          { code: 820, plate: 'BCN1A44', odometer_km: nil },
          { code: 830, plate: 'ABC1D23', odometer_km: 1_250_000 },
        ],
      )
    end

    it 'knows every column of the report' do
      expect(spreadsheet.headers - described_class.known_columns).to be_empty
    end

    context 'when the report has no odometer column' do
      let(:spreadsheet) { atua_spreadsheet(headers: %w[cd_veiculo ds_placa], rows: [{ 'cd_veiculo' => 812.0, 'ds_placa' => 'RHJ4E07' }]) }

      it 'raises a layout error' do
        expect { described_class.call(tenant, spreadsheet) }.to raise_error(Atua::LayoutError, /vl_ultimo_kilometro/)
      end
    end
  end
end
