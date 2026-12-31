require 'rails_helper'

RSpec.describe CargoShipmentForm do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let(:driver_position) { create(:job_position, tenant:, area_type: 'driver') }
  let(:office) { create(:job_position, tenant:, area_type: 'administrative') }
  let(:carioca) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA', job_position: driver_position) }
  let(:consolata) do
    create(:atua_customer, tenant:, code: 7101, name: 'consolata  marialva', document: '12.345.678/0001-90', document_digits: '12345678000190')
  end

  def form_with(**attributes)
    described_class.new(tenant:, customer_code: consolata.code, origin_city_id: maringa.id, destination_state: 'sp',
                        loading_on: Date.new(2026, 12, 14), **attributes)
  end

  describe 'the reason of a change' do
    let!(:shipment) do
      create(:cargo_shipment, tenant:, origin_city: maringa, customer: consolata, loading_on: Date.new(2026, 12, 14), delivery_on: Date.new(2026, 12, 16),
                              recipient_name: 'CONSTRUTORA MINAS', weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00,
                              unloading_contact_phone: '44999990000', notes: "Pátio 2\r\nPortão B", prioritized: true)
    end

    def edit_with(**attributes)
      described_class.for_cargo_shipment(shipment).tap { |form| form.assign_attributes(attributes) }
    end

    it 'is required when any stored value is changed or erased' do
      [{ loading_on: '2026-12-15' }, { delivery_on: '2026-12-17' }, { delivery_on: '' }, { destination_state: 'RJ' }, { recipient_name: '' },
       { weight_tons: '31' }, { freight_rate: '110,00' }, { freight_rate_type: '' }, { notes: 'Pátio 3' }, { prioritized: '0' }].each do |change|
        form = edit_with(**change)

        expect(form).not_to be_valid
        expect(form.errors.full_messages).to eq(['Motivo não pode ficar em branco'])
        expect(edit_with(**change, change_reason_type: 'no_vehicle')).to be_valid
      end
    end

    it 'requires the details of another reason' do
      form = edit_with(loading_on: '2026-12-15', change_reason_type: 'other')

      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to eq([:change_reason_note])
    end

    it 'is not required to fill in blank fields nor to register a shipment' do
      shipment.update!(delivery_on: nil)

      expect(edit_with(delivery_on: '2026-12-16', sender_name: 'USINA MARINGÁ', axles: %w[6])).to be_valid
      expect(form_with).to be_valid
    end

    it 'is not required when the same values come in the format of the screen' do
      form = edit_with(destination_state: ' sp ', weight_tons: '30,0', unloading_contact_phone: '(44) 99999-0000', notes: "Pátio 2\nPortão B")

      expect(form).to be_valid
      expect(form.change_reason_required?).to be(false)
    end

    it 'is not recorded when only blank fields are filled in' do
      expect(edit_with(sender_name: 'USINA MARINGÁ', change_reason_type: 'other', change_reason_note: 'Peso').save).to be(true)
      expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: nil, change_reason_note: nil)
    end

    it 'is recorded with the change' do
      expect(edit_with(loading_on: '2026-12-15', change_reason_type: 'customer_request').save).to be(true)
      expect(shipment.reload.loading_on).to eq(Date.new(2026, 12, 15))
      expect(CargoShipmentVersion.last).to have_attributes(change_reason_type: 'customer_request', change_reason_note: nil)
    end
  end

  describe '#stored_values' do
    let!(:shipment) do
      create(:cargo_shipment, tenant:, origin_city: maringa, customer: consolata, loading_on: Date.new(2026, 12, 14), weight_tons: 30,
                              freight_rate_type: 'per_ton', freight_rate_cents: 100_00)
    end

    it 'keeps the stored values while the form changes and leaves out the blank ones and the total calculated by ton' do
      form = described_class.for_cargo_shipment(shipment)
      form.assign_attributes(loading_on: '2026-12-20', weight_tons: '')

      expect(form.stored_values).to include('customer_code' => 7101, 'loading_on' => Date.new(2026, 12, 14), 'weight_tons' => '30', 'freight_rate' => '100,00')
      expect(form.stored_values.keys).not_to include('delivery_on', 'prioritized', 'freight_total')
    end

    it 'brings the total of a full freight' do
      shipment.update!(freight_rate_type: 'full', freight_rate_cents: nil, freight_total_cents: 500_000)

      expect(described_class.for_cargo_shipment(shipment).stored_values).to include('freight_rate_type' => 'full', 'freight_total' => '5.000,00')
    end

    it 'is empty for a new shipment' do
      expect(form_with.stored_values).to eq({})
    end
  end

  describe 'validations' do
    it 'requires the customer, the origin, the destination state and the loading date' do
      form = described_class.new(tenant:)

      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to contain_exactly(:customer_code, :origin_city_id, :destination_state, :loading_on)
    end

    it 'does not accept a weight that is not a positive number' do
      expect(form_with(weight_tons: '0')).not_to be_valid
      expect(form_with(weight_tons: 'trinta')).not_to be_valid
      expect(form_with(weight_tons: '37,5')).to be_valid
    end

    it 'does not accept a delivery date before the loading date' do
      form = form_with(delivery_on: Date.new(2026, 12, 13))

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['Data de entrega não pode ser antes da data de carregamento'])
      expect(form_with(delivery_on: Date.new(2026, 12, 14))).to be_valid
    end

    it 'only accepts the known axles and body types' do
      expect(form_with(axles: ['', '5', '9'], body_type: ['', 'sider'])).to be_valid

      form = form_with(axles: %w[4], body_type: %w[truck])

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['Eixos contém uma quantidade desconhecida', 'Carroceria contém uma carroceria desconhecida'])
    end

    it 'only accepts a valid delivery time and a phone with the area code' do
      expect(form_with(delivery_time: '07:00', unloading_contact_phone: '(44) 99999-0000')).to be_valid
      expect(form_with(delivery_time: '25:00')).not_to be_valid
      expect(form_with(unloading_contact_phone: '99999-0000')).not_to be_valid
    end

    it 'requires the value of the chosen freight type' do
      form = form_with(freight_rate_type: 'per_ton')
      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to eq([:freight_rate])

      form = form_with(freight_rate_type: 'full', freight_total: '0,00')
      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to eq([:freight_total])
      expect(form_with(freight_rate_type: 'daily')).not_to be_valid
    end

    context 'with groups marked as main cargo takers' do
      let!(:group) { create(:customer_group, tenant:, name: 'GERDAU', in_cargo_shipments_at: Time.current) }
      let!(:gerdau) do
        create(:atua_customer, tenant:, code: 7104, name: 'GERDAU', document: '12.345.678/0002-71', document_digits: '12345678000271',
                               customer_group: group)
      end
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer: consolata) }

      it 'only offers their customers and keeps the customer of an existing shipment' do
        expect(described_class.new(tenant:).customers).to eq([gerdau])
        expect(form_with(customer_code: consolata.code)).not_to be_valid
        expect(described_class.for_cargo_shipment(shipment).customers).to contain_exactly(gerdau, consolata)
      end
    end

    context 'with a group classified by city' do
      let!(:group) { create(:customer_group, tenant:, name: 'GERDAU', in_cargo_shipments_at: Time.current, classified_by_city_at: Time.current) }
      let!(:londrina) do
        create(:atua_customer, tenant:, code: 6738, name: 'GERDAU ACOS LONGOS SA', city: 'LONDRINA', state: 'PR', document_digits: '07358761026478',
                               customer_group: group)
      end
      let!(:cascavel) do
        create(:atua_customer, tenant:, code: 6519, name: 'GERDAU ACOS LONGOS S.A', city: 'CASCAVEL', state: 'PR', document_digits: '07358761024262',
                               customer_group: group)
      end
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer: londrina, customer_name: 'GERDAU ACOS LONGOS SA') }

      it 'saves the group and the city as the name of the customer' do
        form = form_with(customer_code: londrina.code)

        expect { form.save }.to change(CargoShipment, :count).by(1)
        expect(CargoShipment.last).to have_attributes(customer_code: 6738, customer_name: 'GERDAU - LONDRINA/PR')
      end

      it 'renames an existing shipment only when its customer changes' do
        form = described_class.for_cargo_shipment(shipment)
        form.assign_attributes(notes: 'Retirar no pátio 2', change_reason_type: 'scheduling_error')
        expect(form.save).to be(true)
        expect(shipment.reload).to have_attributes(customer_name: 'GERDAU ACOS LONGOS SA', notes: 'Retirar no pátio 2')

        form = described_class.for_cargo_shipment(shipment)
        form.assign_attributes(customer_code: cascavel.code, change_reason_type: 'scheduling_error')
        expect(form.save).to be(true)
        expect(shipment.reload).to have_attributes(customer_code: 6519, customer_name: 'GERDAU - CASCAVEL/PR')
      end
    end

    context 'with a group that requires the order number' do
      let!(:group) { create(:customer_group, tenant:, name: 'INDEMIL', requires_order_number_at: Time.current) }
      let!(:indemil) { create(:atua_customer, tenant:, code: 341, name: 'INDEMIL', document_digits: '61887899000109', customer_group: group) }
      let!(:other_group) { create(:customer_group, tenant: other_tenant, name: 'CONSOLATA', requires_order_number_at: Time.current) }
      let!(:stranger) { create(:atua_customer, tenant: other_tenant, code: consolata.code, customer_group: other_group) }

      it 'requires the number only for the customers of the group' do
        form = form_with(customer_code: indemil.code, order_number: '   ')

        expect(form).not_to be_valid
        expect(form.errors.full_messages).to eq(['Número do pedido não pode ficar em branco'])
        expect(form_with(customer_code: indemil.code, order_number: '4500/A')).to be_valid
        expect(form_with).to be_valid
      end

      it 'lists only the codes of the customers of the tenant that require it' do
        expect(described_class.new(tenant:).order_number_customer_codes).to eq([341])
      end
    end

    context 'when the city of the customer is registered' do
      let!(:monlevade) { create(:city, tenant:, name: 'João Monlevade', state: 'MG') }
      let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer: consolata) }

      def suggested_with(**attributes)
        form = described_class.new(tenant:, customer_code: consolata.code, **attributes)
        form.suggest_origin_city
        form
      end

      it 'suggests it as the origin of a new shipment' do
        expect(suggested_with).to have_attributes(origin_city_id: monlevade.id, suggested_origin_city_id: monlevade.id)
      end

      it 'replaces the previous suggestion and clears it when the customer has none' do
        previous = { origin_city_id: maringa.id, suggested_origin_city_id: maringa.id }

        expect(suggested_with(**previous)).to have_attributes(origin_city_id: monlevade.id, suggested_origin_city_id: monlevade.id)
        expect(suggested_with(**previous, customer_code: nil)).to have_attributes(origin_city_id: nil, suggested_origin_city_id: nil)
      end

      it 'keeps the city chosen by the user' do
        expect(suggested_with(origin_city_id: maringa.id)).to have_attributes(origin_city_id: maringa.id, suggested_origin_city_id: nil)
        expect(suggested_with(origin_city_id: maringa.id, suggested_origin_city_id: monlevade.id))
          .to have_attributes(origin_city_id: maringa.id, suggested_origin_city_id: nil)
      end

      it 'never changes the origin of a stored shipment' do
        form = described_class.for_cargo_shipment(shipment)

        expect { form.suggest_origin_city }.not_to change(form, :attributes)
      end
    end

    it 'limits the length of the order number' do
      expect(form_with(order_number: '1' * 60)).to be_valid

      form = form_with(order_number: '1' * 61)
      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to eq([:order_number])
    end

    context 'with customers without a CNPJ or of another tenant' do
      let!(:person) { create(:atua_customer, tenant:, code: 7102, document: '123.456.789-01', document_digits: '12345678901') }
      let!(:stranger) { create(:atua_customer, tenant: other_tenant, code: 7103) }

      it 'only accepts a customer of the tenant with a CNPJ' do
        expect(described_class.new(tenant:).customers).to eq([consolata])

        form = form_with(customer_code: person.code)
        expect(form).not_to be_valid
        expect(form.errors.full_messages).to eq(['Cliente tomador não é um dos principais tomadores com CNPJ desta empresa'])
        expect(form_with(customer_code: stranger.code)).not_to be_valid
      end
    end

    context 'with an origin city of another tenant' do
      let!(:stranger_city) { create(:city, tenant: other_tenant) }

      it 'does not accept it' do
        form = form_with(origin_city_id: stranger_city.id)

        expect(form).not_to be_valid
        expect(form.errors.full_messages).to eq(['Cidade de origem não pertence a esta empresa'])
      end
    end

    context 'with administrative and other employees' do
      let!(:jonas) { create(:employee, tenant:, legal_id: nil, job_position: office) }
      let!(:dismissed) { create(:employee, tenant:, legal_id: nil, job_position: office, dismissed_on: Date.new(2026, 11, 30)) }
      let!(:stranger) do
        create(:employee, tenant: other_tenant, legal_id: nil, job_position: create(:job_position, tenant: other_tenant, area_type: 'administrative'))
      end

      it 'only accepts active administrative employees of the tenant' do
        expect(form_with(negotiator_id: jonas.id, operator_id: jonas.id)).to be_valid

        [carioca, dismissed, stranger].each do |employee|
          form = form_with(negotiator_id: employee.id, operator_id: employee.id)
          expect(form).not_to be_valid
          expect(form.errors.attribute_names).to eq(%i[negotiator_id operator_id])
        end
      end

      context 'when an employee is listed for the shipments' do
        let!(:listed) { create(:employee, tenant:, legal_id: nil, job_position: office, in_cargo_shipments: true) }
        let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa, customer: consolata, negotiator: jonas) }

        it 'only accepts the listed employee in a new shipment' do
          expect(form_with(negotiator_id: listed.id, operator_id: listed.id)).to be_valid

          form = form_with(negotiator_id: jonas.id, operator_id: jonas.id)
          expect(form).not_to be_valid
          expect(form.errors.attribute_names).to eq(%i[negotiator_id operator_id])
        end

        it 'keeps the employee already stored in the shipment' do
          form = described_class.for_cargo_shipment(shipment)

          expect(form.staff).to contain_exactly(jonas, listed)
          expect(form).to be_valid
        end
      end
    end
  end

  describe '#save' do
    let(:user) { create(:user, tenant:) }

    it 'creates the shipment with the normalized fields and the name of the customer' do
      form = form_with(order_number: ' 4500  A ', destination_city: ' São  Paulo ', delivery_on: Date.new(2026, 12, 16), weight_tons: '37,5',
                       axles: ['', '6', '5', '6'], body_type: ['', 'low_side'], delivery_time: '07:00', sender_name: ' USINA  MARINGÁ ', recipient_name: '  ',
                       unloading_contact_phone: '(44) 99999-0000', freight_rate_type: 'per_ton', freight_rate: '100,00', user:,
                       notes: "  Carga paletizada\n", prioritized: '1')

      expect { form.save }.to change(CargoShipment, :count).by(1)

      expect(CargoShipment.last).to have_attributes(
        tenant:, order_number: '4500 A', customer_code: 7101, customer_name: 'CONSOLATA MARIALVA', origin_city: maringa, destination_city: 'São Paulo',
        destination_state: 'SP', loading_on: Date.new(2026, 12, 14), delivery_on: Date.new(2026, 12, 16), weight_tons: BigDecimal('37.5'),
        axles: [5, 6], body_type: %w[low_side], delivery_time: '07:00', sender_name: 'USINA MARINGÁ', recipient_name: nil, unloading_contact_phone: '44999990000',
        freight_rate_cents: 100_00, freight_total_cents: 375_000, created_by: user, employee: nil, plate: nil, notes: 'Carga paletizada',
        prioritized?: true, canceled?: false
      )
    end

    context 'when the shipment is already forwarded' do
      let!(:shipment) do
        create(:cargo_shipment, tenant:, origin_city: maringa, customer: consolata, employee: carioca, plate: 'RHJ4E07', axles: [9],
                                body_type: %w[sider], freight_rate_type: 'full', freight_total_cents: 500_000, weight_tons: 30)
      end

      it 'keeps the driver, the plate and the full freight and clears the axles' do
        form = described_class.for_cargo_shipment(shipment)
        form.assign_attributes(weight_tons: '38', axles: [''], body_type: [''], change_reason_type: 'customer_request')

        expect(form.save).to be(true)
        expect(shipment.reload).to have_attributes(employee: carioca, plate: 'RHJ4E07', weight_tons: BigDecimal('38'), axles: [], body_type: [],
                                                   freight_total_cents: 500_000)
      end

      it 'clears the freight when no type is chosen' do
        form = described_class.for_cargo_shipment(shipment)
        form.assign_attributes(freight_rate_type: '', change_reason_type: 'board_request')

        expect(form.save).to be(true)
        expect(shipment.reload).to have_attributes(freight_rate_type: nil, freight_rate_cents: nil, freight_total_cents: nil)
      end
    end
  end
end
