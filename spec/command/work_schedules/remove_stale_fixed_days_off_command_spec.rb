require 'rails_helper'

RSpec.describe WorkSchedules::RemoveStaleFixedDaysOffCommand do
  let(:tenant) { create(:tenant) }
  let(:today) { Date.new(2026, 12, 8) }
  let(:workshop) { create(:job_position, tenant:, name: 'MECÂNICO', area_type: 'mechanic', fixed_day_off_type: 'saturday') }
  let!(:mechanic) { create(:employee, tenant:, name: 'MECÂNICO JOÃO', legal_id: nil, job_position: workshop) }
  let!(:clerk) { create(:employee, tenant:, name: 'ADMINISTRATIVO MARIA', legal_id: nil, fixed_day_off_type: 'wednesday') }

  def remaining_rows
    WorkScheduleDay.order(:date, :id).map { |day| [day.employee.name, day.date, day.kind_type] }
  end

  context 'when the fixed days off changed after the automatic entries' do
    before do
      create(:work_schedule_day, tenant:, employee: mechanic, date: Date.new(2026, 12, 12), fixed: true)
      create(:work_schedule_day, tenant:, employee: mechanic, date: Date.new(2026, 12, 14), fixed: true)
      create(:work_schedule_day, tenant:, employee: clerk, date: Date.new(2026, 12, 9), fixed: true)
      create(:work_schedule_day, tenant:, employee: clerk, date: Date.new(2026, 12, 11), fixed: true)
    end

    it 'removes the automatic days off that no longer fall on the fixed day off' do
      expect { described_class.call(tenant, today) }.to change(WorkScheduleDay, :count).by(-2)
      expect(remaining_rows).to eq(
        [
          ['ADMINISTRATIVO MARIA', Date.new(2026, 12, 9), 'day_off'],
          ['MECÂNICO JOÃO', Date.new(2026, 12, 12), 'day_off'],
        ],
      )
    end
  end

  context 'when the employee no longer has a fixed day off' do
    before do
      clerk.update!(fixed_day_off_type: nil)
      create(:work_schedule_day, tenant:, employee: clerk, date: Date.new(2026, 12, 9), fixed: true)
    end

    it 'removes the automatic day off' do
      expect { described_class.call(tenant, today) }.to change(WorkScheduleDay, :count).by(-1)
    end
  end

  context 'when the days off were entered by hand, are past, are Sundays or are leaves' do
    before do
      create(:work_schedule_day, tenant:, employee: clerk, date: Date.new(2026, 12, 10))
      create(:work_schedule_day, tenant:, employee: clerk, date: Date.new(2026, 12, 7), fixed: true)
      create(:work_schedule_day, tenant:, employee: clerk, date: Date.new(2026, 12, 13), fixed: true)
      create(:work_schedule_day, :leave, tenant:, employee: clerk, date: Date.new(2026, 12, 15), fixed: true)
    end

    it 'keeps them' do
      expect { expect(described_class.call(tenant, today)).to eq([]) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when another tenant has a stale automatic day off' do
    let(:other_tenant) { create(:tenant) }
    let(:stranger) { create(:employee, tenant: other_tenant, name: 'OUTRO', legal_id: nil) }

    before { create(:work_schedule_day, tenant: other_tenant, employee: stranger, date: Date.new(2026, 12, 9), fixed: true) }

    it 'removes only the days off of the given tenant' do
      expect { described_class.call(tenant, today) }.not_to change(WorkScheduleDay, :count)
    end
  end
end
