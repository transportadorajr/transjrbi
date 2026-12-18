require 'rails_helper'

RSpec.describe FreightExpenses::CalculateThirdPartyFreightCommand do
  let(:tenant) { create(:tenant) }

  def expenses
    FreightExpense.third_party_freight.joins(:transport_document).order('atua_transport_documents.number')
      .map { |expense| [expense.transport_document.number, expense.base_cents, expense.amount_cents] }
  end

  context 'without the own fleet registered' do
    before do
      gerdau = create(:customer_group, tenant:, name: 'GERDAU')
      create(:atua_customer, tenant:, code: 6678, customer_group: gerdau)
      create(:atua_transport_document, tenant:, taker_code: 6678, plate: 'BOO1099', manifest_numbers: ['41918'], freight_cents: 328_968,
                                       driver_freight_cents: 381_000)
    end

    it 'does not tell the third parties apart, so it does not subtract any driver freight' do
      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 0))
      expect(FreightExpense.count).to eq(0)
    end

    it 'subtracts the driver freight when Atua says the truck belongs to a third party' do
      Atua::TransportDocument.update_all(vehicle_ownership: 'Terceiro')

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 1, removed: 0))
      expect(FreightExpense.third_party_freight.sum(:amount_cents)).to eq(381_000)
    end
  end

  context 'with an own truck missing from the own fleet list' do
    let!(:own_truck) do
      create(:atua_transport_document, tenant:, number: '76510', taker_code: 6678, plate: 'APN7H75', manifest_numbers: ['42194'], freight_cents: 895_327,
                                       driver_freight_cents: 100_000, vehicle_ownership: 'Próprio')
    end

    before do
      create(:own_fleet, tenant:, plates: %w[NLP6A36])
      create(:atua_customer, tenant:, code: 6678, customer_group: create(:customer_group, tenant:, name: 'GERDAU'))
    end

    it 'does not treat it as third party' do
      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 0))
      expect(own_truck.freight_expenses).to be_empty
    end
  end

  context 'with Gerdau trips of third party trucks' do
    let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
    let!(:alameda) { create(:customer_group, tenant:, name: 'ALAMEDA') }
    let!(:first_trip_load) do
      create(:atua_transport_document, tenant:, number: '76196', taker_code: 6678, plate: 'MAM5101', manifest_numbers: ['42007'],
                                       freight_cents: 378_388, driver_freight_cents: 0)
    end
    let!(:first_trip_contract) do
      create(:atua_transport_document, tenant:, number: '76197', taker_code: 6678, plate: 'MAM5101', manifest_numbers: ['42007'],
                                       freight_cents: 154_490, driver_freight_cents: 390_000)
    end
    let!(:second_trip_documents) do
      [['76390', 439_932, 0], ['76391', 159_395, 0], ['76392', 74_384, 0], ['76393', 92_605, 550_000]].map do |number, freight_cents, driver_freight_cents|
        create(:atua_transport_document, tenant:, number:, taker_code: 6678, plate: 'MAM5101', manifest_numbers: ['42122'], freight_cents:,
                                         driver_freight_cents:)
      end
    end

    before do
      create(:own_fleet, tenant:, plates: %w[NLP6A36])
      create(:atua_customer, tenant:, code: 6678, customer_group: gerdau)
      create(:atua_customer, tenant:, code: 477, customer_group: alameda)
      create(:atua_transport_document, tenant:, number: '76011', taker_code: 6678, plate: 'NLP6A36', manifest_numbers: ['41904'],
                                       freight_cents: 563_713, driver_freight_cents: 100_000)
      create(:atua_transport_document, tenant:, number: '76091', taker_code: 477, plate: 'RHL2G11', manifest_numbers: ['41950'],
                                       freight_cents: 2_177_112, driver_freight_cents: 683_018)
      create(:atua_transport_document, tenant:, number: '76036', taker_code: 6678, plate: 'BOO1099', manifest_numbers: ['41918'],
                                       freight_cents: 328_968, driver_freight_cents: 381_000, canceled_at: Time.current)
    end

    it 'splits the driver freight of each trip among its CT-es by their company freight, without mixing the trips of the same plate' do
      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 6, removed: 0))

      expect(expenses).to eq([['76196', 390_000, 276_933], ['76197', 390_000, 113_067], ['76390', 550_000, 315_748],
                              ['76391', 550_000, 114_401], ['76392', 550_000, 53_387], ['76393', 550_000, 66_464]])
      expect(FreightExpense.where(transport_document: [first_trip_load, first_trip_contract]).sum(:amount_cents)).to eq(390_000)
      expect(FreightExpense.where(transport_document: second_trip_documents).sum(:amount_cents)).to eq(550_000)
      expect(FreightExpense.all).to all(have_attributes(tenant:, kind_type: 'third_party_freight', calculated_at: be_present))
    end

    it 'can run again without changing the expenses' do
      described_class.call(tenant)

      expect { expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 0)) }
        .not_to(change { FreightExpense.order(:id).pluck(:id, :amount_cents, :updated_at) })
    end

    context 'with a CT-e of the trip still without its manifest' do
      let!(:unmanifested) do
        create(:atua_transport_document, tenant:, number: '76198', taker_code: 6678, plate: 'MAM5101', manifest_numbers: [],
                                         freight_cents: 100_000, driver_freight_cents: 0)
      end

      it 'joins the CT-e to its trip once its manifest arrives' do
        described_class.call(tenant)
        expect(unmanifested.freight_expenses.third_party_freight).to be_empty

        unmanifested.update!(manifest_numbers: ['42007'])
        described_class.call(tenant)

        expect(FreightExpense.where(transport_document: [first_trip_load, first_trip_contract, unmanifested]).sum(:amount_cents)).to eq(390_000)
        expect(unmanifested.freight_expenses.third_party_freight.sole.amount_cents).to eq(61_623)
      end
    end

    it 'removes the expenses of a trip whose driver freight is gone' do
      described_class.call(tenant)
      first_trip_contract.update!(canceled_at: Time.current)

      expect(described_class.call(tenant)).to eq(described_class::Result.new(saved: 0, removed: 2))
      expect(expenses.map(&:first)).to eq(%w[76390 76391 76392 76393])
    end
  end
end
