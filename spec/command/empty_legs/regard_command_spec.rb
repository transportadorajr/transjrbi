require 'rails_helper'

RSpec.describe EmptyLegs::RegardCommand do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:) }
  let!(:trip) do
    create(:atua_manifest, :with_transport_document, tenant:, code: 41_200, issued_on: Date.new(2026, 10, 3),
                                                     empty_leg_disregarded_at: Time.current, empty_leg_disregarded_by: user)
  end

  it 'considers the trip again and recalculates the empty legs of the plate from its date' do
    expect { described_class.call(trip) }.to have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-03')

    expect(trip.reload).to have_attributes(empty_leg_disregarded_at: nil, empty_leg_disregarded_by: nil)
  end

  context 'when the trip is already considered' do
    before { trip.update!(empty_leg_disregarded: false, empty_leg_disregarded_by: nil) }

    it 'does not schedule a new calculation' do
      expect { described_class.call(trip) }.not_to have_enqueued_job(EmptyLegs::CalculateJob)

      expect(trip.reload.empty_leg_disregarded?).to be(false)
    end
  end
end
