require 'rails_helper'

RSpec.describe WorkSchedules::FixSundayDaysOffCommand do
  let(:tenant) { create(:tenant) }
  let(:sunday) { Date.new(2026, 12, 6) }
  let!(:ipatinga) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }
  let!(:cubatao) { create(:city, tenant:, name: 'Cubatão', state: 'SP') }
  let(:workshop) { create(:job_position, tenant:, name: 'MECÂNICO', area_type: 'mechanic') }
  let(:office) { create(:job_position, tenant:, name: 'ASSISTENTE ADMINISTRATIVO', area_type: 'administrative') }
  let(:road) { create(:job_position, tenant:, name: 'MOTORISTA DE CARRETA', area_type: 'driver') }
  let!(:mechanic) { create(:employee, tenant:, name: 'MECÂNICO JOÃO', legal_id: nil, job_position: workshop) }
  let!(:clerk) { create(:employee, tenant:, name: 'ADMINISTRATIVO MARIA', legal_id: nil, job_position: office) }

  def entry_rows
    WorkScheduleDay.order(:id).map { |day| [day.tenant, day.employee.name, day.date, day.kind_type, day.city&.name, day.notes] }
  end

  context 'when the tenant has employees of every area' do
    before do
      create(:employee, tenant:, name: 'MOTORISTA JOSÉ', legal_id: nil, job_position: road)
      create(:employee, tenant:, name: 'SEM CARGO', legal_id: nil)
    end

    it 'enters the Sunday day off of the mechanics and the administrative staff' do
      expect { described_class.call(tenant, sunday) }.to change(WorkScheduleDay, :count).by(2)
      expect(entry_rows).to eq(
        [
          [tenant, 'MECÂNICO JOÃO', sunday, 'day_off', 'Ipatinga', nil],
          [tenant, 'ADMINISTRATIVO MARIA', sunday, 'day_off', 'Ipatinga', nil],
        ],
      )
      expect(WorkScheduleDay.all).to all(be_fixed)
    end
  end

  context 'when the employee took days off in another city before' do
    before { create(:work_schedule_day, employee: clerk, date: Date.new(2026, 11, 22), city: cubatao) }

    it 'uses the city where the employee took the most days off' do
      described_class.call(tenant, sunday)

      expect(clerk.work_schedule_days.find_by(date: sunday).city).to eq(cubatao)
    end
  end

  context 'when the tenant has no base city' do
    before { ipatinga.update!(base: false) }

    it 'enters the day off without a city' do
      described_class.call(tenant, sunday)

      expect(mechanic.work_schedule_days.find_by(date: sunday).city).to be_nil
    end
  end

  context 'when the Sunday was already entered' do
    before { described_class.call(tenant, sunday) }

    it 'does not enter the same Sunday twice' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when the Sunday is not free or the employee is not on the schedule' do
    before do
      create(:work_schedule_day, :leave, employee: mechanic, date: sunday)
      create(:vacation, employee: clerk, tenant:, acquisition_start_on: Date.new(2025, 1, 1), start_on: Date.new(2026, 12, 1), end_on: Date.new(2026, 12, 20))
      create(:employee, tenant:, name: 'INATIVO', legal_id: nil, job_position: workshop, activated_at: nil)
      create(:employee, tenant:, name: 'FORA DA ESCALA', legal_id: nil, job_position: office, work_schedule_type: 'not_scheduled')
      create(:employee, tenant:, name: 'ADMITIDO DEPOIS', legal_id: nil, job_position: office, admitted_on: Date.new(2026, 12, 7))
    end

    it 'keeps the leave, the vacation and skips the employees out of the schedule' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
      expect(mechanic.work_schedule_days.find_by(date: sunday)).to have_attributes(kind_type: 'leave')
    end
  end

  context 'when another tenant has mechanics' do
    let(:other_tenant) { create(:tenant) }

    before do
      other_workshop = create(:job_position, tenant: other_tenant, name: 'MECÂNICO', area_type: 'mechanic')
      create(:employee, tenant: other_tenant, name: 'MECÂNICO DE OUTRA', legal_id: nil, job_position: other_workshop)
    end

    it 'enters only the days off of the given tenant' do
      described_class.call(tenant, sunday)

      expect(WorkScheduleDay.distinct.pluck(:tenant_id)).to eq([tenant.id])
      expect(WorkScheduleDay.count).to eq(2)
    end
  end
end
