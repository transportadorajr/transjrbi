require 'rails_helper'

RSpec.describe CargoShipmentTraceability do
  let!(:tenant) { create(:tenant) }
  let!(:shipment) { create(:cargo_shipment, tenant:, loading_on: Date.new(2026, 12, 14)) }
  let!(:untouched) { create(:cargo_shipment, tenant:, origin_city: shipment.origin_city) }
  let(:traceability) { described_class.new([shipment, untouched]) }

  it 'counts each save that moved a date that was already set' do
    shipment.update!(delivery_on: Date.new(2026, 12, 16))
    shipment.update!(weight_tons: 30)
    shipment.update!(loading_on: Date.new(2026, 12, 15), delivery_on: Date.new(2026, 12, 17))
    shipment.update!(delivery_on: nil)

    expect(traceability.reschedules_count(shipment)).to eq(2)
    expect(traceability.reschedules_count(untouched)).to eq(0)
  end

  it 'finds the last cancellation only while the shipment is canceled' do
    shipment.validate_cancel(reason_type: 'no_vehicle')
    shipment.validate_reopen
    expect(described_class.new([shipment]).cancellation(shipment)).to be_nil

    shipment.validate_cancel(reason_type: 'customer_request')
    expect(traceability.cancellation(shipment)).to have_attributes(change_reason_type: 'customer_request')
    expect(traceability.cancellation(untouched)).to be_nil
  end

  it 'reads the versions of the whole page with one query' do
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe('sql.active_record') { |event| queries << event.payload[:sql] }
    [shipment, untouched].each { |item| traceability.reschedules_count(item) }
    ActiveSupport::Notifications.unsubscribe(subscriber)

    expect(queries.grep(/FROM "cargo_shipment_versions"/).size).to eq(1)
  end
end
