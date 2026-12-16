require 'rails_helper'

RSpec.describe FreightBillingsHelper do
  def freight_row(empty_share:, awaiting_manifest:)
    zero = Money.from_cents(0)

    Dashboard::Freight::Row.new(key: 'RVR5A33', label: 'RVR5A33', trips_count: 0, loaded_km: 0, empty_km: nil, empty_share:, gross: zero,
                                freight_expenses: zero, expenses: zero, toll: zero, undiscounted_toll: zero, net: zero, gross_per_km: nil,
                                net_per_km: nil, share: 0, previous_gross: nil, awaiting_manifest:)
  end

  describe '#freight_billing_empty_share' do
    it 'shows the empty share of the measured trips' do
      expect(helper.freight_billing_empty_share(freight_row(empty_share: BigDecimal('15.4'), awaiting_manifest: true))).to eq('15,4%')
    end

    it 'shows that the row has no MDF-e when no trip was measured' do
      expect(helper.freight_billing_empty_share(freight_row(empty_share: nil, awaiting_manifest: true))).to eq('Sem MDF-e')
    end

    it 'shows a dash for a row that never gets an MDF-e' do
      expect(helper.freight_billing_empty_share(freight_row(empty_share: nil, awaiting_manifest: false))).to eq('-')
    end
  end

  describe '#freight_billing_pdf_report' do
    let(:row) do
      freight_row(empty_share: nil, awaiting_manifest: false).with(gross: Money.from_cents(123_456_789), toll: Money.from_cents(10_411_963),
                                                                   undiscounted_toll: Money.from_cents(14_388_849), loaded_km: BigDecimal('123456'))
    end
    let(:dashboard) { instance_double(Dashboard::Freight, dimension: 'vehicle', comparison?: false, lists_freights?: false) }

    it 'gives every value column the same width and leaves the name column the widest one' do
      expect(helper.freight_billing_pdf_columns(dashboard).map { |column| [column.label, column.width] }).to eq(
        [['Veículo', '2.6fr'], ['Viagens', '1fr'], ['KM rodado', '1fr'], ['Frete bruto', '1fr'], ['Frete líquido', '1fr'], ['KM vazio', '1fr'],
         ['Vazio no percurso', '1fr'], ['Pedágio JR', '1fr'], ['Pedágio do cliente', '1fr'], ['Bruto/km', '1fr'], ['Líquido/km', '1fr'],
         ['Participação', '1fr']],
      )
    end

    it 'splits the toll by payer and keeps each value on a single line' do
      expect(helper.freight_billing_pdf_row(row, dashboard)).to eq(
        ['RVR5A33', '0', "123.456\u00A0km", "R$\u00A01.234.567,89", "R$\u00A00,00", '-', '-', "R$\u00A0104.119,63", "R$\u00A0143.888,49", '-', '-', '0,0%'],
      )
    end
  end

  describe '#freight_billing_awaiting_manifest_note' do
    let(:measured) { freight_row(empty_share: BigDecimal('15.4'), awaiting_manifest: false) }
    let(:awaiting) { freight_row(empty_share: nil, awaiting_manifest: true) }

    def note(total, rows)
      helper.freight_billing_awaiting_manifest_note(instance_double(Dashboard::Freight, total:), rows)
    end

    it 'shows nothing when every row was measured' do
      expect(note(measured, [measured])).to be_nil
    end

    it 'shows the note only next to the column, hidden on a phone, when just a row has no MDF-e' do
      expect(note(measured, [measured, awaiting])).to include('Sem MDF-e: o CT-e ainda não está em um MDF-e', 'd-none d-lg-block')
    end

    it 'shows the note on every screen when the total card has no MDF-e' do
      expect(note(awaiting, [awaiting])).to include('Sem MDF-e: o CT-e ainda não está em um MDF-e')
      expect(note(awaiting, [awaiting])).not_to include('d-none')
    end
  end

  describe '#freight_billing_km' do
    it 'shows a dash for a distance that was not measured' do
      expect(helper.freight_billing_km(nil)).to eq('-')
      expect(helper.freight_billing_km(BigDecimal('1234.6'))).to eq('1.235 km')
    end
  end
end
