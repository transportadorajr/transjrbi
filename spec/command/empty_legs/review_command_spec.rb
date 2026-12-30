require 'rails_helper'

RSpec.describe EmptyLegs::ReviewCommand do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:) }
  let!(:next_trip) do
    create(:atua_manifest, :with_transport_document, tenant:, code: 42_402, issued_on: Date.new(2026, 12, 10), trip_started_at: Time.zone.local(2026, 12, 10, 8))
  end
  let!(:empty_leg) { create(:empty_leg, tenant:, previous_manifest_code: 42_401, next_manifest_code: 42_402, distance_km: 300) }

  before { create(:atua_manifest, :with_transport_document, tenant:, code: 42_401, closed_at: Time.zone.local(2026, 12, 10, 18)) }

  def review(decision_type)
    described_class.call(empty_leg, decision_type:, reason: 'Conferido', user:)
  end

  it 'keeps the leg and its km when it is confirmed' do
    expect { review('confirmed') }.not_to have_enqueued_job(EmptyLegs::CalculateJob)

    expect(empty_leg.reload.distance_km).to eq(300)
    expect(empty_leg).not_to be_pending_review
    expect(next_trip.reload).not_to be_empty_leg_disregarded
  end

  it 'disregards the trip and keeps the decision' do
    expect { review('disregarded') }.to change(EmptyLeg, :count).by(-1).and have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-12-10')

    expect(next_trip.reload).to have_attributes(empty_leg_disregarded?: true, empty_leg_disregarded_by: user)
    expect(next_trip.empty_leg_reviews.sole).to have_attributes(decision_type: 'disregarded', reason: 'Conferido', user:)
  end

  it 'returns the decision already recorded instead of repeating it' do
    recorded = review('confirmed')

    expect { expect(review('disregarded')).to eq(recorded) }.not_to change(EmptyLegReview, :count)
  end
end
