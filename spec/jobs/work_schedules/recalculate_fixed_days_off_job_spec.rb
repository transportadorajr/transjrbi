require 'rails_helper'

RSpec.describe WorkSchedules::RecalculateFixedDaysOffJob do
  let!(:tenant) { create(:tenant) }

  around { |example| travel_to(Time.zone.local(2026, 12, 8, 10)) { example.run } }

  before do
    allow(WorkSchedules::FixSundayDaysOffCommand).to receive(:call).and_return([])
    allow(WorkSchedules::FixWeekdayDaysOffCommand).to receive(:call).and_return([])
    allow(WorkSchedules::RemoveStaleFixedDaysOffCommand).to receive(:call).and_return([])
  end

  it 'removes the upcoming automatic days off that no longer match the fixed day off', flipper: { hr: :tenant } do
    described_class.perform_now(tenant.id)

    expect(WorkSchedules::RemoveStaleFixedDaysOffCommand).to have_received(:call).with(tenant, Date.new(2026, 12, 8))
  end

  it 'enters the remaining fixed days off of the current week and the days off of the coming week', flipper: { hr: :tenant } do
    described_class.perform_now(tenant.id)

    expect(WorkSchedules::FixWeekdayDaysOffCommand).to have_received(:call).with(tenant, Date.new(2026, 12, 6), from: Date.new(2026, 12, 8))
    expect(WorkSchedules::FixSundayDaysOffCommand).to have_received(:call).once
    expect(WorkSchedules::FixSundayDaysOffCommand).to have_received(:call).with(tenant, Date.new(2026, 12, 13))
    expect(WorkSchedules::FixWeekdayDaysOffCommand).to have_received(:call).with(tenant, Date.new(2026, 12, 13))
    expect(WorkSchedules::FixWeekdayDaysOffCommand).to have_received(:call).twice
  end

  it 'does nothing for a tenant without the HR module' do
    described_class.perform_now(tenant.id)

    expect(WorkSchedules::FixSundayDaysOffCommand).not_to have_received(:call)
    expect(WorkSchedules::FixWeekdayDaysOffCommand).not_to have_received(:call)
    expect(WorkSchedules::RemoveStaleFixedDaysOffCommand).not_to have_received(:call)
  end
end
