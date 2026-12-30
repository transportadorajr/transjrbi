require 'rails_helper'

RSpec.describe EmptyLegReviewForm do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:) }
  let!(:next_trip) { create(:atua_manifest, tenant:, code: 42_402, trip_started_at: Time.zone.local(2026, 12, 10, 8)) }
  let!(:empty_leg) { create(:empty_leg, tenant:, previous_manifest_code: 42_401, next_manifest_code: next_trip.code, distance_km: 300) }

  before { create(:atua_manifest, tenant:, code: 42_401, closed_at: Time.zone.local(2026, 12, 10, 18)) }

  def form(**attributes)
    described_class.new(empty_leg:, user:, decision_type: 'confirmed', reason: ' Nova coleta ', **attributes)
  end

  it 'records the decision with the reason' do
    expect { form.save }.to change(EmptyLegReview, :count).by(1)

    expect(EmptyLegReview.last).to have_attributes(decision_type: 'confirmed', reason: 'Nova coleta', user:, previous_manifest_code: 42_401,
                                                   next_manifest_code: 42_402)
  end

  it 'requires a known decision and the reason' do
    expect(form(decision_type: 'other').tap(&:valid?).errors[:decision_type]).to eq(['não pode ficar em branco'])
    expect(form(reason: ' ').tap(&:valid?).errors).to be_of_kind(:reason, :blank)
    expect(form(reason: 'a' * 501)).not_to be_valid
  end

  it 'refuses a leg that is no longer to be checked' do
    form.save

    expect(form.tap(&:valid?).errors[:base]).to eq(['Esta viagem não está mais a conferir.'])
  end
end
