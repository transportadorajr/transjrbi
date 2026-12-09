require 'rails_helper'

RSpec.describe RevenueProjectionHistoriesHelper do
  describe '#revenue_projection_period_link_class' do
    it 'highlights the selected period' do
      expect(helper.revenue_projection_period_link_class('week', 'week')).to eq('btn btn-sm btn-primary')
      expect(helper.revenue_projection_period_link_class('month', 'week')).to eq('btn btn-sm btn-outline-secondary')
    end
  end

  describe '#revenue_projection_history_chart' do
    let(:history) { instance_double(Dashboard::RevenueProjectionHistory, snapshot_period?: true, chart_data:) }

    before { allow(helper).to receive(:line_chart) }

    context 'when the month has a single day' do
      let(:chart_data) { [{ name: 'Projeção', data: { '01/12' => 6_921_019 } }, { name: 'Faturado', data: { '01/12' => 293_554 } }] }

      it 'draws the points so the single day is visible' do
        helper.revenue_projection_history_chart(history)

        expect(helper).to have_received(:line_chart).with(anything, hash_including(points: true))
      end
    end

    context 'when the month has more than one day' do
      let(:chart_data) { [{ name: 'Projeção', data: { '01/12' => 6_921_019, '02/12' => 6_160_135 } }] }

      it 'draws only the lines' do
        helper.revenue_projection_history_chart(history)

        expect(helper).to have_received(:line_chart).with(anything, hash_including(points: false))
      end
    end
  end
end
