require 'rails_helper'

RSpec.describe ExportShipmentsHelper do
  let(:tenant) { create(:tenant) }
  let(:employee) { create(:employee, tenant:, name: 'JOSÉ DA SILVA', nickname: 'CARIOCA') }
  let(:shipment) do
    create(:export_shipment, tenant:, employee:, plate: 'RHJ4E07', trailer_plate: 'SEB1A22', argentine_toll_cents: 150_00, freight_cents: 9_000_00)
  end

  before { allow(helper).to receive(:can?) { |action, _| permissions.include?(action) } }

  context 'when the user can only read' do
    let(:permissions) { %i[read] }

    it 'offers only the details in the menu' do
      expect(helper.export_shipments_menu(shipment).pluck(:name)).to eq(%i[show])
    end
  end

  context 'when the user can change' do
    let(:permissions) { %i[read update] }

    it 'offers to cancel or to reopen according to the status' do
      expect(helper.export_shipments_menu(shipment).pluck(:name)).to eq(%i[show edit cancel])
      shipment.update!(canceled: true)
      expect(helper.export_shipments_menu(shipment).pluck(:name)).to eq(%i[show edit reopen])
    end

    it 'shows the toll only in a shipment to Argentina' do
      expect(helper.export_shipment_detail_items(shipment)).to include(argentine_toll: 'R$ 150,00', freight: 'R$ 9.000,00')
      shipment.update!(recipient_type: 'aceros_py', argentine_toll_cents: nil)
      expect(helper.export_shipment_detail_items(shipment)).not_to have_key(:argentine_toll)
    end
  end

  context 'when the user cannot read the freight' do
    let(:permissions) { [] }

    it 'leaves the freight out of the details, the PDF and the spreadsheet' do
      expect(helper.export_shipment_detail_items(shipment)).not_to have_key(:freight)
      expect(helper.export_shipments_pdf_report([shipment]).columns.map(&:label)).not_to include('Valor do frete')
      expect(helper.export_shipments_xlsx_sheet(ExportShipment.all).columns.map(&:name)).not_to include('freight_cents')
    end
  end

  describe '#export_shipment_vehicle_and_driver' do
    let(:permissions) { [] }

    it 'joins the plates and the driver' do
      expect(helper.export_shipment_vehicle_and_driver(shipment))
        .to eq('RHJ4E07 / SEB1A22 <small class="d-block text-body-secondary">JOSÉ DA SILVA (CARIOCA)</small>')
    end
  end
end
