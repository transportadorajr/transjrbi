require 'rails_helper'

RSpec.describe ExportShipmentForm do
  let(:tenant) { create(:tenant) }
  let(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let(:driver_position) { create(:job_position, tenant:, area_type: 'driver') }
  let!(:carioca) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', job_position: driver_position) }
  let!(:tractor) { create(:atua_vehicle, tenant:, plate: 'RHJ4E07') }
  let!(:trailer) { create(:atua_vehicle, tenant:, plate: 'SEB1A22', category: 'Carreta') }

  def form_with(**attributes)
    described_class.new(tenant:, sender_type: 'arcelor', recipient_type: 'acindar_tablada', product_type: 'wire_rod', weight_tons: '37,5',
                        arrived_on: '2026-12-14', national_invoice_numbers: '492998', **attributes)
  end

  it 'saves a shipment still waiting at the terminal' do
    user = create(:user, tenant:)

    expect { expect(form_with(user:).save).to be(true) }.to change(ExportShipment, :count).by(1)
    expect(ExportShipment.last).to have_attributes(tenant:, created_by: user, weight_tons: 37.5, arrived_on: Date.new(2026, 12, 14),
                                                   national_invoice_numbers: %w[492998],
                                                   departed_on: nil, plate: nil, trailer_plate: nil, employee: nil, freight_cents: nil)
  end

  it 'requires the cargo data' do
    form = described_class.new(tenant:)

    expect(form).not_to be_valid
    expect(form.errors.attribute_names).to contain_exactly(:sender_type, :recipient_type, :product_type, :arrived_on, :weight_tons, :national_invoice_numbers)
  end

  it 'saves every national invoice number once and without formatting' do
    form = form_with(national_invoice_numbers: ' 492.998, 000492997;492998  188082,')

    expect { expect(form.save).to be(true) }.to change(ExportShipment, :count).by(1)
    expect(ExportShipment.last.national_invoice_numbers).to eq(%w[492998 492997 188082])
    expect(described_class.for_export_shipment(ExportShipment.last).national_invoice_numbers).to eq('492998, 492997, 188082')
  end

  it 'refuses national invoice numbers that are not valid' do
    ['NF 492998', '492998/97', '1234.5678', '000', ',', '1234567890', '4' * 44].each do |national_invoice_numbers|
      form = form_with(national_invoice_numbers:)

      expect(form).not_to be_valid
      expect(form.errors.full_messages)
        .to eq(['Notas fiscais nacionais deve ter só os números das notas, com até 9 dígitos, separados por vírgula'])
    end
  end

  context 'with a shipment registered without the national invoice numbers' do
    let!(:shipment) { create(:export_shipment, tenant:, national_invoice_numbers: []) }

    it 'requires them when changing the shipment' do
      form = described_class.for_export_shipment(shipment)

      expect(form).not_to be_valid
      expect(form.errors.attribute_names).to contain_exactly(:national_invoice_numbers)
    end
  end

  it 'requires the driver and both plates once there is a departure' do
    form = form_with(departed_on: '2026-12-15')

    expect(form).not_to be_valid
    expect(form.errors.attribute_names).to contain_exactly(:plate, :trailer_plate, :employee_id)
    expect(form_with(departed_on: '2026-12-15', plate: 'rhj-4e07', trailer_plate: 'SEB1A22', employee_id: carioca.id)).to be_valid
  end

  it 'refuses a departure before the arrival' do
    form = form_with(departed_on: '2026-12-13', plate: tractor.plate, trailer_plate: trailer.plate, employee_id: carioca.id)

    expect(form).not_to be_valid
    expect(form.errors.full_messages).to eq(['Saída do veículo não pode ser antes da chegada no terminal'])
  end

  it 'accepts only tractors, trailers and drivers of the own fleet of the tenant' do
    create(:atua_vehicle, tenant:, plate: 'TER1A11', ownership: 'Terceiro')
    create(:atua_vehicle, tenant: other_tenant, plate: 'OUT1A11')
    stranger = create(:employee, tenant: other_tenant, job_position: create(:job_position, tenant: other_tenant, area_type: 'driver'))

    %w[TER1A11 OUT1A11 SEB1A22].each { |plate| expect(form_with(plate:)).not_to be_valid }
    expect(form_with(trailer_plate: 'RHJ4E07')).not_to be_valid
    expect(form_with(employee_id: stranger.id)).not_to be_valid
  end

  it 'keeps the stored driver and plates that left the fleet' do
    shipment = create(:export_shipment, tenant:, employee: carioca, plate: 'OLD1A11', trailer_plate: 'OLD2A22')
    carioca.update!(activated: false)

    expect(described_class.for_export_shipment(shipment)).to be_valid
  end

  it 'refuses weights and values that are not valid' do
    %w[0 -1 abc].each { |weight_tons| expect(form_with(weight_tons:)).not_to be_valid }
    %w[-1 abc].each { |customs_cost| expect(form_with(customs_cost:)).not_to be_valid }
  end

  it 'erases the Argentine toll when the recipient moves to Paraguay' do
    shipment = create(:export_shipment, tenant:, argentine_toll_cents: 150_00, customs_cost_cents: 300_00)
    form = described_class.for_export_shipment(shipment)
    form.recipient_type = 'aceros_py'

    expect(form.save).to be(true)
    expect(shipment.reload).to have_attributes(recipient_type: 'aceros_py', argentine_toll_cents: nil, customs_cost_cents: 300_00)
  end
end
