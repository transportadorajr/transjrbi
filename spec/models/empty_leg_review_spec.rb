require 'rails_helper'

RSpec.describe EmptyLegReview do
  let!(:tenant) { create(:tenant) }

  it 'requires the decision and a reason within the limit' do
    expect(build(:empty_leg_review, tenant:)).to be_valid
    expect(build(:empty_leg_review, tenant:, decision_type: nil)).not_to be_valid
    expect(build(:empty_leg_review, tenant:, reason: '')).not_to be_valid
    expect(build(:empty_leg_review, tenant:, reason: 'a' * 501)).not_to be_valid
  end

  it 'refuses a user of another tenant' do
    review = build(:empty_leg_review, tenant:, user: create(:user, tenant: create(:tenant)))

    expect(review).not_to be_valid
    expect(review.errors[:user]).to eq(['deve ser da mesma empresa da viagem'])
  end

  it 'lists the last decision first' do
    first = create(:empty_leg_review, tenant:)
    last = create(:empty_leg_review, tenant:)

    expect(described_class.recent_first).to eq([last, first])
  end
end
