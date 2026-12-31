require 'rails_helper'

describe CargoShipmentPdfHelper do
  let!(:tenant) { create(:tenant) }
  let!(:driver) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', legal_id: '52998224725') }

  describe '#cargo_shipment_pdf_driver_fields' do
    it 'shows the driver with the formatted CPF' do
      shipment = build(:cargo_shipment, tenant:, employee: driver)

      expect(helper.cargo_shipment_pdf_driver_fields(shipment)).to eq([['Motorista', 'JOSÉ DA SILVA'], ['CPF', '529.982.247-25']])
    end

    it 'leaves the CPF blank when the driver has none' do
      driver.update!(legal_id: nil)

      expect(helper.cargo_shipment_pdf_driver_fields(build(:cargo_shipment, tenant:, employee: driver)).last).to eq(['CPF', nil])
    end

    it 'leaves both fields blank without a driver' do
      expect(helper.cargo_shipment_pdf_driver_fields(build(:cargo_shipment, tenant:)).map(&:last)).to eq([nil, nil])
    end
  end

  describe '#cargo_shipment_pdf_third_party_fields' do
    it 'shows the third party only when there is no driver of the fleet' do
      third_party = build(:cargo_shipment, tenant:, forwarding_note: 'AMARAL BIGOLIN')
      fleet = build(:cargo_shipment, tenant:, forwarding_note: 'AMARAL BIGOLIN', employee: driver)

      expect(helper.cargo_shipment_pdf_third_party_fields(third_party)).to eq([['Transportador terceiro', 'AMARAL BIGOLIN']])
      expect(helper.cargo_shipment_pdf_third_party_fields(fleet)).to eq([])
    end
  end

  describe '#cargo_shipment_pdf_vehicle_fields' do
    it 'shows both plates and leaves the one of the trailer blank when it is missing' do
      complete = build(:cargo_shipment, tenant:, plate: 'RHJ4E07', trailer_plate: 'BBB2B22')

      expect(helper.cargo_shipment_pdf_vehicle_fields(complete).first(2)).to eq([['Placa do cavalo', 'RHJ4E07'], ['Placa da carreta', 'BBB2B22']])
      expect(helper.cargo_shipment_pdf_vehicle_fields(build(:cargo_shipment, tenant:)).second).to eq(['Placa da carreta', nil])
    end
  end

  describe '#cargo_shipment_pdf_button' do
    it 'is not offered for a canceled shipment' do
      expect(helper.cargo_shipment_pdf_button(build(:cargo_shipment, tenant:, canceled_at: Time.current))).to be_nil
    end
  end
end
