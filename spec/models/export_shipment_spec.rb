require 'rails_helper'

RSpec.describe ExportShipment do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }

  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  describe 'validations' do
    it 'requires a positive weight and the arrival at the terminal' do
      shipment = build(:export_shipment, tenant:, weight_tons: 0, arrived_on: nil)

      expect(shipment).not_to be_valid
      expect(shipment.errors.attribute_names).to contain_exactly(:weight_tons, :arrived_on)
    end

    it 'refuses unknown senders, recipients and products' do
      shipment = build(:export_shipment, tenant:, sender_type: 'gerdau', recipient_type: 'outro', product_type: 'soja', argentine_toll_cents: nil)

      expect(shipment).not_to be_valid
      expect(shipment.errors.attribute_names).to contain_exactly(:sender_type, :recipient_type, :product_type)
    end

    it 'refuses a departure before the arrival' do
      shipment = build(:export_shipment, tenant:, arrived_on: Date.new(2026, 12, 14), departed_on: Date.new(2026, 12, 13))

      expect(shipment).not_to be_valid
      expect(shipment.errors.full_messages).to eq(['Saída do veículo não pode ser antes da chegada no terminal'])
    end

    it 'refuses the Argentine toll in a shipment to Paraguay' do
      expect(build(:export_shipment, tenant:, recipient_type: 'ferrosider', argentine_toll_cents: 100)).to be_valid
      expect(build(:export_shipment, tenant:, recipient_type: 'ferropar_py', argentine_toll_cents: 100)).not_to be_valid
    end

    it 'refuses a driver of another tenant' do
      shipment = build(:export_shipment, tenant:, employee: create(:employee, tenant: other_tenant))

      expect(shipment).not_to be_valid
      expect(shipment.errors.full_messages).to eq(['Motorista deve ser da mesma empresa da carga'])
    end
  end

  describe '#country' do
    it 'comes from the recipient' do
      countries = described_class.recipient_types.keys.index_with { |recipient| described_class.country_of(recipient) }

      expect(countries).to eq('acindar_tablada' => :argentina, 'acindar_mercedes' => :argentina, 'ferrosider' => :argentina,
                              'aceros_py' => :paraguay, 'ferropar_py' => :paraguay)
      expect(build(:export_shipment, recipient_type: 'aceros_py').country_name).to eq('Paraguai')
    end
  end

  describe 'status' do
    let!(:waiting) { create(:export_shipment, tenant:, arrived_on: Date.new(2026, 12, 10)) }
    let!(:scheduled) { create(:export_shipment, tenant:, departed_on: Date.new(2026, 12, 15)) }
    let!(:departed) { create(:export_shipment, tenant:, departed_on: Date.new(2026, 12, 14)) }
    let!(:canceled) { create(:export_shipment, tenant:, departed_on: Date.new(2026, 12, 14), canceled_at: Time.current) }

    it 'is the same in each record and in the filter' do
      expect([waiting, scheduled, departed, canceled].map(&:status)).to eq(%i[at_terminal at_terminal departed canceled])
      expect(described_class.by_status('at_terminal')).to contain_exactly(waiting, scheduled)
      expect(described_class.by_status('departed')).to contain_exactly(departed)
      expect(described_class.by_status('canceled')).to contain_exactly(canceled)
      expect(described_class.by_status('unknown').count).to eq(4)
    end

    it 'becomes departed when the departure date arrives' do
      travel_to Time.zone.local(2026, 12, 15, 0, 1)

      expect(scheduled.status).to eq(:departed)
      expect(described_class.departed).to contain_exactly(scheduled, departed)
    end
  end

  describe 'filters' do
    let!(:argentine) { create(:export_shipment, tenant:, arrived_on: Date.new(2026, 12, 10)) }
    let!(:paraguayan) do
      create(:export_shipment, tenant:, sender_type: 'usiminas', recipient_type: 'aceros_py', product_type: 'coil', arrived_on: Date.new(2026, 12, 12))
    end

    it 'narrows by period, sender, recipient, country and product' do
      expect(described_class.arrived_from('2026-12-11')).to contain_exactly(paraguayan)
      expect(described_class.arrived_until('2026-12-11')).to contain_exactly(argentine)
      expect(described_class.by_sender('usiminas')).to contain_exactly(paraguayan)
      expect(described_class.by_recipient('acindar_tablada')).to contain_exactly(argentine)
      expect(described_class.by_country('paraguay')).to contain_exactly(paraguayan)
      expect(described_class.by_product('coil')).to contain_exactly(paraguayan)
    end

    it 'ignores unknown values' do
      %i[arrived_from arrived_until by_sender by_recipient by_country by_product].each do |scope|
        expect(described_class.public_send(scope, 'invalid').count).to eq(2)
      end
    end
  end

  describe '#validate_cancel and #validate_reopen' do
    let(:shipment) { create(:export_shipment, tenant:) }

    context 'when the shipment was registered without the national invoice numbers' do
      let!(:shipment) { create(:export_shipment, tenant:, national_invoice_numbers: []) }

      it 'cancels the shipment' do
        expect(shipment.validate_cancel).to be_truthy
        expect(shipment.reload).to be_canceled
      end
    end

    it 'cancels once and reopens once' do
      expect(shipment.validate_cancel).to be_truthy
      expect(shipment.reload).to be_canceled
      expect(shipment.validate_cancel).to be_nil
      expect(shipment.errors.full_messages).to eq(['Esta carga já está cancelada.'])

      expect(shipment.validate_reopen).to be_truthy
      expect(shipment.reload).not_to be_canceled
      expect(shipment.validate_reopen).to be_nil
      expect(shipment.errors.full_messages).to eq(['Esta carga não está cancelada.'])
    end
  end

  it 'has a translated header for every exported column' do
    expect(described_class.export_columns.reject(&:translated?)).to be_empty
  end
end
