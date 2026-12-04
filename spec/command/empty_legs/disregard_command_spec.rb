require 'rails_helper'

RSpec.describe EmptyLegs::DisregardCommand do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:, name: 'Bruna Dona') }
  let!(:previous_trip) { create(:atua_manifest, :with_transport_document, tenant:, code: 41_100, issued_on: Date.new(2026, 10, 1)) }
  let!(:trip) { create(:atua_manifest, :with_transport_document, tenant:, code: 41_200, issued_on: Date.new(2026, 10, 3)) }
  let!(:leg) { create(:empty_leg, tenant:, previous_manifest_code: 41_100, next_manifest_code: 41_200) }

  it 'disregards the trip, removes its leg and recalculates the next trips of the plate from its date' do
    travel_to Time.zone.local(2026, 12, 4, 10) do
      expect { described_class.call(trip, user) }.to change(EmptyLeg, :count).by(-1)
        .and have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-03')

      expect(trip.reload).to have_attributes(empty_leg_disregarded_at: Time.zone.local(2026, 12, 4, 10), empty_leg_disregarded_by: user)
      expect(EmptyLeg.exists?(leg.id)).to be(false)
    end
  end

  context 'with a CE trip' do
    let!(:ce) do
      create(:atua_transport_document, tenant:, code: 94_633, document_kind: 'ce', plate: 'RHJ4E07', issued_at: Time.zone.local(2026, 10, 2, 10))
    end
    let!(:ce_leg) { create(:empty_leg, tenant:, previous_manifest_code: 41_100, next_manifest_code: nil, next_transport_document_code: 94_633) }

    it 'disregards the CE and recalculates from the day it was issued' do
      expect { described_class.call(ce, user) }.to change(EmptyLeg, :count).by(-1)
        .and have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-02')

      expect(ce.reload.empty_leg_disregarded?).to be(true)
      expect(EmptyLeg.exists?(ce_leg.id)).to be(false)
    end
  end

  context 'when the trip is already disregarded' do
    let!(:other_user) { create(:user, tenant:) }

    before { trip.update!(empty_leg_disregarded_at: Time.zone.local(2026, 11, 1, 8), empty_leg_disregarded_by: other_user) }

    it 'keeps the first disregard without scheduling a new calculation' do
      expect { described_class.call(trip, user) }.not_to have_enqueued_job(EmptyLegs::CalculateJob)

      expect(trip.reload).to have_attributes(empty_leg_disregarded_at: Time.zone.local(2026, 11, 1, 8), empty_leg_disregarded_by: other_user)
    end
  end
end
