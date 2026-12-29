require 'rails_helper'

RSpec.describe FreightExpense do
  let(:tenant) { create(:tenant) }

  describe 'validations' do
    it 'requires the rule of a commission' do
      expense = build(:freight_expense, tenant:, commission_rule: nil)

      expect(expense).not_to be_valid
      expect(expense.errors[:commission_rule]).to eq(['não pode ficar em branco'])
    end

    it 'requires the rate, the weight and the rate per ton of a tonnage cost' do
      expense = build(:freight_expense, :tonnage, tenant:, tonnage_rate: nil, weight_tons: nil, rate_cents: nil)

      expect(expense).not_to be_valid
      expect(expense.errors.attribute_names).to contain_exactly(:tonnage_rate, :weight_tons, :rate_cents)
    end

    it 'accepts a tonnage cost without base and percentage' do
      expect(build(:freight_expense, :tonnage, tenant:)).to be_valid
    end

    it 'requires the truck group, the base and the percentage of a fuel cost' do
      expense = build(:freight_expense, :fuel, tenant:, truck_group: nil, base_cents: nil, percentage: nil)

      expect(expense).not_to be_valid
      expect(expense.errors.attribute_names).to contain_exactly(:truck_group, :base_cents, :percentage)
    end

    it 'requires the rate, the base and the percentages of a cargo insurance' do
      expense = build(:freight_expense, :insurance, tenant:, insurance_rate: nil, base_cents: nil, percentage: nil, iof_percentage: nil)

      expect(expense).not_to be_valid
      expect(expense.errors.attribute_names).to contain_exactly(:insurance_rate, :base_cents, :percentage, :iof_percentage)
    end

    it 'requires the rate, the base and the percentage of an anticipation' do
      expense = build(:freight_expense, :anticipation, tenant:, anticipation_rate: nil, base_cents: nil, anticipation_percentage: nil)

      expect(expense).not_to be_valid
      expect(expense.errors.attribute_names).to contain_exactly(:anticipation_rate, :base_cents, :anticipation_percentage)
    end

    it 'requires the base of an employer INSS' do
      expense = build(:freight_expense, :employer_inss, tenant:, base_cents: nil)

      expect(expense).not_to be_valid
      expect(expense.errors.attribute_names).to contain_exactly(:base_cents)
    end

    it 'keeps the five decimal places of the anticipation percentage' do
      expense = create(:freight_expense, :anticipation, tenant:)

      expect(expense.reload.anticipation_percentage).to eq(BigDecimal('1.23608'))
    end

    it 'accepts a cargo insurance without commission rule' do
      expect(build(:freight_expense, :insurance, tenant:)).to be_valid
    end

    it 'accepts a single commission per transport document' do
      existing = create(:freight_expense, tenant:)
      duplicated = build(:freight_expense, tenant:, transport_document: existing.transport_document)

      expect(duplicated).not_to be_valid
      expect(duplicated.errors[:kind_type]).to eq(['já está em uso'])
    end
  end

  describe 'scopes' do
    let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
    let(:arcelor) { create(:customer_group, tenant:, name: 'ARCELORMITTAL') }
    let(:usiminas_rule) { create(:commission_rule, tenant:, customer_group: usiminas) }
    let(:arcelor_rule) { create(:commission_rule, tenant:, customer_group: arcelor) }
    let(:september) { create(:atua_transport_document, tenant:, number: '74001', issued_at: Time.zone.local(2026, 9, 30, 10)) }
    let(:october) { create(:atua_transport_document, tenant:, number: '74002', issued_at: Time.zone.local(2026, 10, 1, 10)) }
    let!(:september_expense) { create(:freight_expense, tenant:, commission_rule: usiminas_rule, transport_document: september) }
    let!(:october_expense) { create(:freight_expense, tenant:, commission_rule: arcelor_rule, transport_document: october) }

    it 'filters by the issue date of the transport document' do
      expect(described_class.by_period_start('2026-10-01')).to contain_exactly(october_expense)
      expect(described_class.by_period_end('2026-09-30')).to contain_exactly(september_expense)
    end

    it 'filters by the start and end dates together' do
      november = create(:atua_transport_document, tenant:, number: '74010', issued_at: Time.zone.local(2026, 11, 2, 10))
      november_expense = create(:freight_expense, tenant:, commission_rule: arcelor_rule, transport_document: november)

      expect(described_class.by_period_start('2026-10-01').by_period_end('2026-10-31')).to contain_exactly(october_expense)
      expect(described_class.by_period_start('2026-11-01').by_period_end('2026-11-30')).to contain_exactly(november_expense)
      expect(described_class.by_period_start('2026-12-16').by_period_end('2026-12-17')).to be_empty
    end

    it 'keeps the cargo insurance and the fuel of the taker customer group' do
      customer = create(:atua_customer, tenant:, name: 'USIMINAS IPATINGA', customer_group: usiminas)
      document = create(:atua_transport_document, tenant:, number: '76448', taker_code: customer.code)
      commission = create(:freight_expense, tenant:, commission_rule: usiminas_rule, transport_document: document)
      tonnage = create(:freight_expense, :tonnage, tenant:, tonnage_rate: create(:tonnage_rate, tenant:, customer_group: usiminas),
                                                   transport_document: document)
      insurance = create(:freight_expense, :insurance, tenant:, transport_document: document)
      fuel = create(:freight_expense, :fuel, tenant:, transport_document: document)

      expect(described_class.by_customer_group(usiminas.id).by_transport_document_number('76448'))
        .to contain_exactly(commission, tonnage, insurance, fuel)
      expect(described_class.by_customer_group(usiminas.id).by_kind('insurance')).to contain_exactly(insurance)
      expect(described_class.by_customer_group(arcelor.id)).to contain_exactly(october_expense)
    end

    it 'filters by the transport document number and by the customer group of the rule' do
      expect(described_class.by_transport_document_number(' 74001 ')).to contain_exactly(september_expense)
      expect(described_class.by_customer_group(arcelor.id)).to contain_exactly(october_expense)
    end

    it 'filters by the customer group of the tonnage rate and by kind' do
      tonnage = create(:freight_expense, :tonnage, tenant:, tonnage_rate: create(:tonnage_rate, tenant:, customer_group: usiminas),
                                                   transport_document: october)

      expect(described_class.by_customer_group(usiminas.id)).to contain_exactly(september_expense, tonnage)
      expect(described_class.by_kind('tonnage')).to contain_exactly(tonnage)
    end

    it 'filters the cargo insurance by kind' do
      insurance = create(:freight_expense, :insurance, tenant:, transport_document: october)

      expect(described_class.by_kind('insurance')).to contain_exactly(insurance)
      expect(described_class.by_customer_group(arcelor.id)).to contain_exactly(october_expense)
    end

    it 'filters the tarp lining by kind and by the customer group of the taker' do
      moinho = create(:customer_group, tenant:, name: 'MOINHO REGIO', terms: ['MOINHO REGIO'])
      customer = create(:atua_customer, tenant:, name: 'MOINHO REGIO ALIMENTOS S/A', customer_group: moinho)
      document = create(:atua_transport_document, tenant:, taker_code: customer.code)
      tarp_lining = create(:freight_expense, :tarp_lining, tenant:, transport_document: document)

      expect(described_class.by_kind('tarp_lining')).to contain_exactly(tarp_lining)
      expect(described_class.by_customer_group(moinho.id)).to contain_exactly(tarp_lining)
      expect(described_class.by_customer_group(arcelor.id)).to contain_exactly(october_expense)
    end
  end

  describe 'export insurance' do
    it 'splits the national insurance from the international insurance with its IOF' do
      expense = build(:freight_expense, :insurance, tenant:, international_percentage: BigDecimal('0.065'), international_insurance_cents: 650,
                                                    iof_percentage: BigDecimal('7.38'), iof_cents: 48, amount_cents: 918)

      expect(expense).to be_export_insurance
      expect(expense.national_insurance).to eq(Money.from_cents(220))
      expect(expense.international_insurance_with_iof).to eq(Money.from_cents(698))
    end

    it 'keeps the whole amount as the national insurance of a national cargo' do
      expense = build(:freight_expense, :insurance, tenant:)

      expect(expense).not_to be_export_insurance
      expect(expense).not_to be_national_iof
      expect(expense.national_insurance).to eq(Money.from_cents(220))
    end

    it 'keeps the IOF of the national insurance in the national insurance' do
      expense = build(:freight_expense, :insurance, tenant:, national_iof_percentage: BigDecimal('7.38'), national_iof_cents: 16,
                                                    international_percentage: BigDecimal('0.065'), international_insurance_cents: 650,
                                                    iof_percentage: BigDecimal('7.38'), iof_cents: 48, amount_cents: 934)

      expect(expense).to be_national_iof
      expect(expense.national_insurance).to eq(Money.from_cents(236))
      expect(expense.international_insurance_with_iof).to eq(Money.from_cents(698))
    end
  end
end
