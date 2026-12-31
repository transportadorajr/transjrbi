require 'rails_helper'

RSpec.describe FreightSplitSummariesHelper do
  describe '#freight_split_summary_customer_shares' do
    def cards(**)
      row = Dashboard::FreightSplitSummary::CustomerRow.new(customer: 'ARCELOR', **)

      Capybara.string(helper.freight_split_summary_customer_shares([row])).all('.counter-card')
        .map { |card| [card.find('.counter-label').text, card.find('.counter-value').text] }
    end

    it 'shows the value and the percentage of each share' do
      expect(cards(fleet_cents: 4_000_000, international_cents: 2_000_000)).to eq(
        [['Frota (67%)', 'R$ 40.000,00'], ['Exportação (33%)', 'R$ 20.000,00'], ['Frete total', 'R$ 60.000,00']],
      )
    end

    it 'leaves the percentages out without freight' do
      expect(cards(fleet_cents: 0, international_cents: 0)).to eq(
        [['Frota', 'R$ 0,00'], ['Exportação', 'R$ 0,00'], ['Frete total', 'R$ 0,00']],
      )
    end

    it 'shows nothing without customers' do
      expect(helper.freight_split_summary_customer_shares([])).to be_nil
    end
  end

  describe '#freight_split_summary_explanation' do
    def items(rules)
      Capybara.string(helper.freight_split_summary_explanation(rules)).all('li').map(&:text)
    end

    let(:arcelor) do
      'Arcelor: o CT-e é o trecho nacional e todo o seu frete fica com a frota. O CE é o trecho internacional, conta como ' \
        'exportação e leva o peso da carga.'
    end
    let(:total) { 'O total da empresa não muda: o rateio só separa quanto é da frota e quanto é da exportação.' }

    it 'explains only the Arcelor CEs and the company total without rules' do
      expect(items([])).to eq([arcelor, total])
    end

    it 'explains the export rate, the plate and the driver of each rule before the Arcelor CEs' do
      ferrosider = build(:freight_split_rule)
      other = build(:freight_split_rule, name: 'Gerdau x Paraguai', rate_cents: 42_050, international_plate: 'INT6R02',
                                         international_driver_name: 'MARIA SOUZA')

      expect(items([ferrosider, other])).to eq(
        [
          'Usiminas x Ferrosider: R$ 500,00 por tonelada vão para a exportação (placa INT6R01, motorista JECI FERREIRA DE SOUZA JUNIOR). ' \
          'O resto do frete fica com a frota (caminhão e motorista do CT-e).',
          'Gerdau x Paraguai: R$ 420,50 por tonelada vão para a exportação (placa INT6R02, motorista MARIA SOUZA). ' \
          'O resto do frete fica com a frota (caminhão e motorista do CT-e).',
          arcelor,
          total,
        ],
      )
    end

    it 'explains a rule whose rate per ton stays with the fleet' do
      cubatao = build(:freight_split_rule, name: 'Usiminas Cubatão x Ferrosider', rate_cents: 42_000, rate_target_type: 'fleet')

      expect(items([cubatao]).first).to eq(
        'Usiminas Cubatão x Ferrosider: R$ 420,00 por tonelada ficam com a frota (caminhão e motorista do CT-e). O resto do frete vai ' \
        'para a exportação (placa INT6R01, motorista JECI FERREIRA DE SOUZA JUNIOR).',
      )
    end
  end
end
