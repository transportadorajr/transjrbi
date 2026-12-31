require 'rails_helper'

RSpec.describe CargoShipment do
  let(:tenant) { create(:tenant) }
  let(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }

  describe 'validations' do
    it 'requires the customer, the loading date and a two letter destination state' do
      shipment = described_class.new(tenant:, origin_city: maringa, destination_state: 'São Paulo')

      expect(shipment).not_to be_valid
      expect(shipment.errors.attribute_names).to contain_exactly(:customer_name, :loading_on, :destination_state)
    end

    it 'does not accept unknown axles, delivery time or plate' do
      shipment = build(:cargo_shipment, tenant:, origin_city: maringa, axles: [4], delivery_time: '7h', plate: 'ABC')

      expect(shipment).not_to be_valid
      expect(shipment.errors.attribute_names).to contain_exactly(:axles, :delivery_time, :plate)
    end

    context 'with employees and users of another tenant' do
      let!(:other_tenant) { create(:tenant) }
      let!(:employee) { create(:employee, tenant: other_tenant) }
      let!(:user) { create(:user, tenant: other_tenant) }

      it 'does not accept them' do
        shipment = build(:cargo_shipment, tenant:, origin_city: maringa, employee:, negotiator: employee, operator: employee, created_by: user)

        expect(shipment).not_to be_valid
        expect(shipment.errors.attribute_names).to contain_exactly(:employee, :negotiator, :operator, :created_by)
      end
    end

    it 'does not accept a weight that is not positive' do
      shipment = build(:cargo_shipment, tenant:, origin_city: maringa, weight_tons: 0)

      expect(shipment).not_to be_valid
      expect(shipment.errors.attribute_names).to eq([:weight_tons])
    end
  end

  describe '.staff_of' do
    let!(:office) { create(:job_position, tenant:, area_type: 'administrative') }
    let!(:active) { create(:employee, tenant:, name: 'ANA', legal_id: nil, job_position: office) }
    let!(:dismissed) { create(:employee, tenant:, name: 'BETO', legal_id: nil, job_position: office, dismissed_on: Date.yesterday) }
    let!(:unlisted) { create(:employee, tenant:, name: 'CAIO', legal_id: nil, job_position: office, dismissed_on: Date.yesterday) }
    let!(:driver) { create(:employee, tenant:, name: 'DAVI', legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'driver')) }
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, negotiator: dismissed) }

    it 'brings the active administrative employees and the ones already in a shipment' do
      expect(tenant.employees.active_administrative).to eq([active])
      expect(described_class.staff_of(tenant)).to eq([active, dismissed])
    end

    context 'when an employee is listed for the shipments' do
      before { driver.update!(in_cargo_shipments: true) }

      it 'brings the listed employee and the ones already in a shipment' do
        expect(described_class.staff_of(tenant)).to eq([dismissed, driver])
      end
    end
  end

  describe 'freight total' do
    let(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00) }

    it 'is the weight times the rate per ton and follows the weight' do
      expect(shipment.freight_total_cents).to eq(300_000)

      shipment.update!(weight_tons: BigDecimal('30.555'))
      expect(shipment.freight_total_cents).to eq(305_550)

      shipment.update!(weight_tons: nil)
      expect(shipment.freight_total_cents).to be_nil
    end

    it 'does not change with the weight when the freight is full' do
      shipment.update!(freight_rate_type: 'full', freight_rate_cents: nil, freight_total_cents: 500_000)
      shipment.update!(weight_tons: 40)

      expect(shipment.reload.freight_total_cents).to eq(500_000)
    end
  end

  describe 'export' do
    let!(:customer) { create(:atua_customer, tenant:, code: 7101, document: '12.345.678/0001-90', document_digits: '12345678000190') }
    let!(:shipment) do
      create(:cargo_shipment, tenant:, origin_city: maringa, customer:, delivery_on: Date.new(2026, 12, 18), axles: [5, 6], body_type: %w[sider low_side])
    end

    it 'exports the CNPJ of the customer, the axles and the translated body types' do
      columns = described_class.export_columns.index_by(&:name)

      expect(columns['customer_code'].header).to eq('CNPJ do cliente')
      expect(columns['customer_code'].value(shipment)).to eq('12.345.678/0001-90')
      expect(columns['axles'].value(shipment)).to eq('5, 6')
      expect(columns['body_type'].value(shipment)).to eq('Sider, Grade baixa')
      expect(columns['delivery_on'].header).to eq('Data de entrega')
    end

    it 'has a translated header for every column' do
      expect(described_class.export_columns.reject(&:translated?).map(&:name)).to eq([])
    end
  end

  describe '#status' do
    let(:driver) { create(:employee, tenant:) }

    it 'is open without a driver or a forwarding note' do
      expect(build(:cargo_shipment, tenant:, origin_city: maringa).status).to eq(:open)
    end

    it 'is forwarded with a driver or a forwarding note' do
      expect(build(:cargo_shipment, tenant:, origin_city: maringa, employee: driver).status).to eq(:forwarded)
      expect(build(:cargo_shipment, tenant:, origin_city: maringa, forwarding_note: 'AMARAL BIGOLIN').status).to eq(:forwarded)
    end

    it 'is canceled even when the shipment was forwarded' do
      expect(build(:cargo_shipment, tenant:, origin_city: maringa, employee: driver, canceled_at: Time.current).status).to eq(:canceled)
    end
  end

  describe '.by_status' do
    let!(:open) { create(:cargo_shipment, tenant:, origin_city: maringa) }
    let!(:with_driver) { create(:cargo_shipment, tenant:, origin_city: maringa, employee: create(:employee, tenant:)) }
    let!(:with_note) { create(:cargo_shipment, tenant:, origin_city: maringa, forwarding_note: 'AMARAL BIGOLIN') }
    let!(:canceled) { create(:cargo_shipment, tenant:, origin_city: maringa, forwarding_note: 'GILSON', canceled_at: Time.current) }

    it 'filters the shipments by the derived status' do
      expect(described_class.by_status('open')).to contain_exactly(open)
      expect(described_class.by_status('forwarded')).to contain_exactly(with_driver, with_note)
      expect(described_class.by_status('canceled')).to contain_exactly(canceled)
      expect(described_class.by_status('unknown')).to contain_exactly(open, with_driver, with_note, canceled)
    end
  end

  describe 'loading date scopes' do
    let!(:monday) { create(:cargo_shipment, tenant:, origin_city: maringa, loading_on: Date.new(2026, 12, 14)) }
    let!(:tuesday) { create(:cargo_shipment, tenant:, origin_city: maringa, loading_on: Date.new(2026, 12, 15)) }

    it 'keeps the shipments inside the period and ignores an invalid date' do
      expect(described_class.loading_from('2026-12-15')).to contain_exactly(tuesday)
      expect(described_class.loading_until('2026-12-14')).to contain_exactly(monday)
      expect(described_class.loading_from('15/12/2026')).to contain_exactly(monday, tuesday)
    end
  end

  describe '.by_order_number' do
    let!(:order) { create(:cargo_shipment, tenant:, origin_city: maringa, order_number: 'PED-4500') }
    let!(:other) { create(:cargo_shipment, tenant:, origin_city: maringa, order_number: '9100') }

    it 'finds the shipments by part of the number, without wildcards' do
      expect(described_class.by_order_number(' ped-45 ')).to contain_exactly(order)
      expect(described_class.by_order_number('%')).to be_empty
    end
  end

  describe '.by_origin_macro_region' do
    let(:north) { create(:macro_region, tenant:, name: 'NORTE DO PARANÁ', state: 'PR', city_names: ['Maringá']) }
    let(:northwest) { create(:macro_region, tenant:, name: 'NOROESTE DO PARANÁ', state: 'PR', city_names: ['Paranavaí']) }
    let!(:from_maringa) { create(:cargo_shipment, tenant:, origin_city: north.cities.first) }
    let!(:from_paranavai) { create(:cargo_shipment, tenant:, origin_city: northwest.cities.first) }

    it 'keeps the shipments whose origin city belongs to the macro region' do
      expect(described_class.by_origin_macro_region(northwest.id)).to contain_exactly(from_paranavai)
    end
  end

  describe '#validate_cancel' do
    context 'when the shipment is active' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }

      it 'cancels the shipment' do
        expect(shipment.validate_cancel(reason_type: 'customer_request')).to be(true)
        expect(shipment.reload).to be_canceled
      end
    end

    context 'when the shipment is already canceled' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, canceled_at: Time.current) }

      it 'adds an error' do
        expect(shipment.validate_cancel(reason_type: 'customer_request')).to be_nil
        expect(shipment.errors.full_messages).to eq(['Esta carga já está cancelada.'])
      end
    end
  end

  describe '#overwrites?' do
    let!(:shipment) do
      create(:cargo_shipment, tenant:, origin_city: maringa, weight_tons: 30, axles: [6, 9], notes: "Pátio 2\r\nPortão B", prioritized: true)
    end

    it 'is true only when a stored value is replaced or erased' do
      expect(shipment.overwrites?(weight_tons: BigDecimal('31'))).to be(true)
      expect(shipment.overwrites?(weight_tons: nil)).to be(true)
      expect(shipment.overwrites?(axles: [6])).to be(true)
      expect(shipment.overwrites?(prioritized: false)).to be(true)
      expect(shipment.overwrites?(delivery_on: Date.current, plate: 'RHJ4E07')).to be(false)
    end

    it 'ignores the same value written in another way' do
      expect(shipment.overwrites?(weight_tons: '30.000', axles: [9, 6], notes: "Pátio 2\nPortão B", prioritized: true)).to be(false)
    end
  end

  describe '#update_with_reason!' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }

    it 'records the reason only in the version of that change' do
      shipment.update_with_reason!({ loading_on: Date.current + 1 }, reason_type: 'other', reason_note: 'Feriado')
      shipment.update!(weight_tons: 20)

      expect(shipment.versions.reorder(:id).last(2).map { |version| [version.change_reason_type, version.change_reason_note] })
        .to eq([%w[other Feriado], [nil, nil]])
    end
  end

  describe '#validate_reopen' do
    context 'when the shipment is canceled' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, canceled_at: Time.current) }

      it 'reopens the shipment' do
        expect(shipment.validate_reopen).to be(true)
        expect(shipment.reload).not_to be_canceled
      end
    end

    context 'when the shipment is not canceled' do
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }

      it 'adds an error' do
        expect(shipment.validate_reopen).to be_nil
        expect(shipment.errors.full_messages).to eq(['Esta carga não está cancelada.'])
      end
    end
  end

  describe '#in_progress?' do
    before { travel_to Time.zone.local(2026, 12, 18, 9) }

    it 'lasts until the delivery date, or three days after the loading when there is none' do
      expect(build(:cargo_shipment, loading_on: Date.new(2026, 12, 10), delivery_on: Date.new(2026, 12, 18))).to be_in_progress
      expect(build(:cargo_shipment, loading_on: Date.new(2026, 12, 10), delivery_on: Date.new(2026, 12, 17))).not_to be_in_progress
      expect(build(:cargo_shipment, loading_on: Date.new(2026, 12, 15), delivery_on: nil)).to be_in_progress
      expect(build(:cargo_shipment, loading_on: Date.new(2026, 12, 14), delivery_on: nil)).not_to be_in_progress
    end
  end

  describe '#driver_unreachable?' do
    let!(:instance) { create(:evolution_instance, tenant:, connection_status_type: 'open') }
    let!(:driver) { create(:employee, tenant:, legal_id: nil, driver: create(:driver, tenant:)) }
    let!(:contact) { create(:copilot_contact, tenant:, employee: driver) }
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, employee: driver, loading_on: Date.current) }

    it 'is false while the WhatsApp is connected and the driver has a contact' do
      expect(shipment).not_to be_driver_unreachable
    end

    it 'is true when the WhatsApp is disconnected or the contact is deactivated, even for a canceled shipment' do
      instance.update!(connection_status_type: 'closed')
      expect(shipment).to be_driver_unreachable

      instance.update!(connection_status_type: 'open')
      contact.update!(activated: false)
      shipment.validate_cancel(reason_type: 'customer_request')
      expect(shipment).to be_driver_unreachable
    end

    it 'is false for a shipment without a driver of the fleet' do
      shipment.update!(employee: nil, forwarding_note: 'GILSON')

      expect(shipment).not_to be_driver_unreachable
    end

    context 'when the driver is a third party' do
      let!(:third_party) { create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'third_party_driver')) }

      it 'is false even without a contact' do
        shipment.update!(employee: third_party)

        expect(shipment).not_to be_driver_unreachable
      end
    end
  end
end
