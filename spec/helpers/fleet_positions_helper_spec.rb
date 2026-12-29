require 'rails_helper'

RSpec.describe FleetPositionsHelper do
  describe '#fleet_position_counters' do
    let(:counts) { { total: 5, without_shipment: 4, with_shipment: 1, on_trip: 3, at_base: 2 } }

    it 'warns only about the trucks without a shipment' do
      cards = Capybara.string(helper.fleet_position_counters(counts)).all('.counter-card')

      expect(cards.map { |card| [card.find('.counter-label').text, card.find('.counter-value').text, card.find('.counter-value')[:class][/value-\w+/]] }).to eq(
        [%w[Caminhões 5 value-dark], ['Sem carga', '4', 'value-warning'], ['Com carga', '1', 'value-success'],
         ['Em viagem', '3', 'value-cyan'], ['Na base', '2', 'value-teal']],
      )
    end
  end
end
