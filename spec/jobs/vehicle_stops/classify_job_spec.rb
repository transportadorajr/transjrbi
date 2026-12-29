require 'rails_helper'

RSpec.describe VehicleStops::ClassifyJob do
  let!(:tenants) { create_list(:tenant, 2) }

  it 'classifies the stops of every tenant, even when one of them fails' do
    allow(VehicleStops::ClassifyCommand).to receive(:call).with(tenants.first).and_raise(ActiveRecord::Deadlocked)
    allow(VehicleStops::ClassifyCommand).to receive(:call).with(tenants.last)
    allow(Rails.error).to receive(:report)

    described_class.perform_now

    expect(VehicleStops::ClassifyCommand).to have_received(:call).with(tenants.last)
    expect(Rails.error).to have_received(:report).once
  end
end
