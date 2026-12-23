require 'rails_helper'

RSpec.describe CopilotMetricsHelper do
  def dashboard(**attributes)
    instance_double(Dashboard::Copilot, messages_count: 1_200, errors_count: 2, total_tokens: 15_000, input_tokens: 14_000, output_tokens: 1_000,
                                        not_found_rate: BigDecimal('12.34'), cost: nil, **attributes)
  end

  def cards(dashboard)
    Capybara.string(helper.copilot_metrics_cards(dashboard)).all('.counter-card').map { |card| card.text.squish }
  end

  describe '#copilot_metrics_cards' do
    it 'leaves the cost out while the prices are unknown' do
      expect(cards(dashboard)).to eq(['Mensagens1.200', 'Não encontrei12,3%', 'Com erro2', 'Tokens15.000'])
    end

    it 'shows the estimated cost in dollars' do
      expect(cards(dashboard(cost: Money.from_cents(1_234, 'USD'))).last).to eq('Custo estimadoUS$ 12,34')
    end

    it 'does not show a used amount below a cent as zero' do
      expect(cards(dashboard(cost: Money.from_cents(0, 'USD'))).last).to eq('Custo estimadomenos de US$ 0,01')
      expect(cards(dashboard(cost: Money.from_cents(0, 'USD'), total_tokens: 0)).last).to eq('Custo estimadoUS$ 0,00')
    end

    it 'shows no rate when nothing was looked up' do
      expect(cards(dashboard(not_found_rate: nil))[1]).to eq('Não encontrei-')
    end
  end

  describe '#copilot_metrics_cost_note' do
    it 'links to the prices only for who can change the integrations' do
      helper.define_singleton_method(:cannot?) { |*| false }
      expect(helper.copilot_metrics_cost_note(dashboard)).to include('Informar os preços', '14.000 tokens de entrada e 1.000 de saída.')

      helper.define_singleton_method(:cannot?) { |*| true }
      expect(helper.copilot_metrics_cost_note(dashboard)).not_to include('Informar os preços')
    end
  end
end
