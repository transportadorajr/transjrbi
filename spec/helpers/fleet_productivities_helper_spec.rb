require 'rails_helper'

RSpec.describe FleetProductivitiesHelper do
  let!(:tenant) { create(:tenant) }

  def dashboard
    Dashboard::FleetProductivity.new(tenant.empty_legs, macro_regions: tenant.macro_regions)
  end

  describe '#fleet_productivity_km' do
    it 'rounds the distance and shows a dash without one' do
      expect(helper.fleet_productivity_km(BigDecimal('1234.6'))).to eq('1.235 km')
      expect(helper.fleet_productivity_km(nil)).to eq('-')
    end
  end

  describe '#fleet_productivity_routes_chart_card' do
    context 'without a measured empty leg' do
      before { create(:empty_leg, tenant:, status_type: 'unrouted', distance_km: nil) }

      it 'shows no chart' do
        expect(helper.fleet_productivity_routes_chart_card(dashboard)).to be_nil
      end
    end

    context 'with more measured routes than fit in the minimum height' do
      before do
        destination = create(:location, lookup_key: '|IPATINGA|MG', city: 'IPATINGA', state: 'MG')
        10.times do |index|
          origin = create(:location, lookup_key: "|CIDADE #{index}|MG", city: "CIDADE #{index}", state: 'MG')
          create(:empty_leg, tenant:, next_manifest_code: 50_000 + index, origin:, destination:, distance_km: 100 + index)
        end
      end

      it 'lets the names go above the bars and reserves the height for them' do
        card = helper.fleet_productivity_routes_chart_card(dashboard)

        expect(card).to include('"stackedLabels":{"display":true}')
        expect(card).to include('height: 560px')
      end
    end
  end

  describe '#fleet_productivity_legs_path' do
    let(:route) { Dashboard::FleetProductivity::Ranking.new(key: 'IPATINGA|MG|BETIM|MG', label: 'IPATINGA/MG → BETIM/MG', legs_count: 1, total_km: 10) }

    it 'opens the trips of the route keeping only the filters of the screen' do
      controller.request.query_parameters.merge!(start_date: '2026-10-01', end_date: '2026-10-31', plate: 'RVR2C34', empty_routes_page: '2')

      expect(helper.fleet_productivity_legs_path(route)).to eq(
        '/fleet_productivity/legs?end_date=2026-10-31&key=IPATINGA%7CMG%7CBETIM%7CMG&plate=RVR2C34&start_date=2026-10-01',
      )
    end
  end
end
