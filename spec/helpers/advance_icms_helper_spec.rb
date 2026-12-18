require 'rails_helper'

RSpec.describe AdvanceIcmsHelper do
  describe '#advance_icms_summary' do
    let(:totals) do
      { icms: Money.from_cents(120_000), guide: Money.from_cents(50_005),
        icms_by_status: { paid: Money.from_cents(40_000), divergent: Money.from_cents(10_000), pending: Money.from_cents(20_000),
                          not_expected: Money.from_cents(50_000) },
        guide_by_status: { paid: Money.from_cents(40_000), divergent: Money.from_cents(10_005), pending: Money.zero,
                           not_expected: Money.zero } }
    end

    it 'keeps the ICMS of the CT-es without an expected guide out of the guide difference' do
      expect(helper.advance_icms_summary(totals)).to eq(
        'ICMS dos CT-es' => Money.from_cents(120_000),
        'Guias de ICMS lançadas' => Money.from_cents(50_005),
        'Diferença nos CT-es com guia esperada' => Money.from_cents(-19_995),
        'ICMS com guia pendente (provisionado)' => Money.from_cents(20_000),
        'ICMS dos CT-es sem guia esperada (fora das pendências)' => Money.from_cents(50_000),
      )
    end
  end
end
