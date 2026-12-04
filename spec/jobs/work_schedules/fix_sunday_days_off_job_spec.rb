require 'rails_helper'

RSpec.describe WorkSchedules::FixSundayDaysOffJob do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }

  around { |example| travel_to(Time.zone.local(2026, 11, 30, 5)) { example.run } }

  before do
    allow(WorkSchedules::FixSundayDaysOffCommand).to receive(:call).and_return([])
    allow(WorkSchedules::FixWeekdayDaysOffCommand).to receive(:call).and_return([])
  end

  it 'enters the coming Sunday of the tenants with the HR module', flipper: { hr: :tenant } do
    described_class.perform_now

    expect(WorkSchedules::FixSundayDaysOffCommand).to have_received(:call).once
    expect(WorkSchedules::FixSundayDaysOffCommand).to have_received(:call).with(tenant, Date.new(2026, 12, 6))
  end

  it 'enters the fixed weekday days off of the week starting on the coming Sunday', flipper: { hr: :tenant } do
    described_class.perform_now

    expect(WorkSchedules::FixWeekdayDaysOffCommand).to have_received(:call).once
    expect(WorkSchedules::FixWeekdayDaysOffCommand).to have_received(:call).with(tenant, Date.new(2026, 12, 6))
  end

  it 'enters the given Sunday', flipper: { hr: :tenant } do
    described_class.perform_now(sunday: '2026-12-13')

    expect(WorkSchedules::FixSundayDaysOffCommand).to have_received(:call).with(tenant, Date.new(2026, 12, 13))
  end

  it 'is scheduled on Monday at 5h' do
    expect(GoodJob.configuration.cron.fetch(:work_schedules_fixed_sunday_days_off).slice(:cron, :class))
      .to eq(cron: '0 5 * * 1 America/Sao_Paulo', class: 'WorkSchedules::FixSundayDaysOffJob')
  end
end
