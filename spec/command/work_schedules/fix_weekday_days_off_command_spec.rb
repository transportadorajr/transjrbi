require 'rails_helper'

RSpec.describe WorkSchedules::FixWeekdayDaysOffCommand do
  let(:tenant) { create(:tenant) }
  let(:sunday) { Date.new(2026, 12, 6) }
  let(:saturday) { Date.new(2026, 12, 12) }
  let(:wednesday) { Date.new(2026, 12, 9) }
  let!(:ipatinga) { create(:city, tenant:, name: 'Ipatinga', state: 'MG', base: true) }
  let(:workshop) { create(:job_position, tenant:, name: 'MECÂNICO', area_type: 'mechanic', fixed_day_off_type: 'saturday') }
  let(:office) { create(:job_position, tenant:, name: 'ASSISTENTE ADMINISTRATIVO', area_type: 'administrative') }
  let!(:mechanic) { create(:employee, tenant:, name: 'MECÂNICO JOÃO', legal_id: nil, job_position: workshop) }

  def entry_rows
    WorkScheduleDay.order(:id).map { |day| [day.tenant, day.employee.name, day.date, day.kind_type, day.city&.name] }
  end

  context 'when the employees have fixed days off of their own or of the job position' do
    before do
      create(:employee, tenant:, name: 'MECÂNICO PEDRO', legal_id: nil, job_position: workshop, fixed_day_off_type: 'monday')
      create(:employee, tenant:, name: 'ADMINISTRATIVO MARIA', legal_id: nil, job_position: office, fixed_day_off_type: 'wednesday')
      create(:employee, tenant:, name: 'ADMINISTRATIVO SEM FOLGA', legal_id: nil, job_position: office)
      create(:employee, tenant:, name: 'SEM CARGO', legal_id: nil)
    end

    it 'enters the fixed day off of the employee before the one of the job position' do
      expect { described_class.call(tenant, sunday) }.to change(WorkScheduleDay, :count).by(3)
      expect(entry_rows).to eq(
        [
          [tenant, 'MECÂNICO JOÃO', saturday, 'day_off', 'Ipatinga'],
          [tenant, 'MECÂNICO PEDRO', Date.new(2026, 12, 7), 'day_off', 'Ipatinga'],
          [tenant, 'ADMINISTRATIVO MARIA', wednesday, 'day_off', 'Ipatinga'],
        ],
      )
      expect(WorkScheduleDay.all).to all(be_fixed)
    end
  end

  context 'when the week is already under way' do
    before { create(:employee, tenant:, name: 'MECÂNICO PEDRO', legal_id: nil, job_position: workshop, fixed_day_off_type: 'monday') }

    it 'enters only the days off from the given date on' do
      expect { described_class.call(tenant, sunday, from: Date.new(2026, 12, 8)) }.to change(WorkScheduleDay, :count).by(1)
      expect(entry_rows).to eq([[tenant, 'MECÂNICO JOÃO', saturday, 'day_off', 'Ipatinga']])
    end
  end

  context 'when the fixed day off was already entered' do
    before { described_class.call(tenant, sunday) }

    it 'does not enter the same day twice' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when the administrator entered a leave on the fixed day off' do
    before { create(:work_schedule_day, :leave, employee: mechanic, date: saturday) }

    it 'keeps the leave and does not move the day off to another day' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
      expect(mechanic.work_schedule_days.pluck(:date, :kind_type)).to eq([[saturday, 'leave']])
    end
  end

  context 'when the administrator entered the two days off of the week' do
    before do
      create(:work_schedule_day, employee: mechanic, date: sunday)
      create(:work_schedule_day, employee: mechanic, date: wednesday)
    end

    it 'does not enter a third day off' do
      expect { described_class.call(tenant, sunday) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when the week has one day off and a medical certificate' do
    before do
      create(:work_schedule_day, employee: mechanic, date: sunday)
      create(:work_schedule_day, :leave, employee: mechanic, date: wednesday)
    end

    it 'does not count the leave as a day off' do
      expect { described_class.call(tenant, sunday) }.to change(WorkScheduleDay, :count).by(1)
      expect(mechanic.work_schedule_days.find_by(date: saturday)).to have_attributes(kind_type: 'day_off')
    end
  end

  context 'when the employee is suspended on the fixed day off' do
    before do
      create(:disciplinary_action, :suspension, employee: mechanic, occurred_on: Date.new(2026, 12, 9),
                                                suspension_start_on: Date.new(2026, 12, 10), suspension_days: 3)
    end

    it 'does not enter the day off on the suspension' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when the employee had a warning on the week' do
    before { create(:disciplinary_action, employee: mechanic, occurred_on: saturday) }

    it 'enters the day off' do
      expect { described_class.call(tenant, sunday) }.to change(WorkScheduleDay, :count).by(1)
    end
  end

  context 'when the employee is on vacation' do
    before do
      create(:vacation, employee: mechanic, tenant:, acquisition_start_on: Date.new(2025, 1, 1), start_on: Date.new(2026, 12, 1),
                        end_on: Date.new(2026, 12, 20))
    end

    it 'does not enter the day off' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when the driver is on a trip on the fixed day off' do
    let!(:driver) { create(:driver, tenant:, code: 501) }

    before do
      mechanic.update!(driver:)
      manifest = create(:atua_manifest, tenant:, trip_started_at: Time.zone.local(2026, 12, 11, 8), closed_at: Time.zone.local(2026, 12, 13, 18))
      transport_document = create(:atua_transport_document, tenant:, driver_code: 501)
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: transport_document.number)
    end

    it 'does not enter the day off on the trip' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when the employee is not on the schedule' do
    before do
      mechanic.update!(work_schedule_type: 'not_scheduled')
      create(:employee, tenant:, name: 'INATIVO', legal_id: nil, job_position: workshop, activated: false)
      create(:employee, tenant:, name: 'ADMITIDO DEPOIS', legal_id: nil, job_position: workshop, admitted_on: Date.new(2026, 12, 13))
      create(:employee, tenant:, name: 'ADMITIDO NA SEMANA', legal_id: nil, job_position: office, fixed_day_off_type: 'monday',
                        admitted_on: Date.new(2026, 12, 8))
    end

    it 'skips the employees out of the schedule and the days before the admission' do
      expect { expect(described_class.call(tenant, sunday)).to eq([]) }.not_to change(WorkScheduleDay, :count)
    end
  end

  context 'when another tenant has fixed days off' do
    before do
      other_tenant = create(:tenant)
      other_workshop = create(:job_position, tenant: other_tenant, name: 'MECÂNICO', fixed_day_off_type: 'friday')
      create(:employee, tenant: other_tenant, name: 'MECÂNICO DE OUTRA', legal_id: nil, job_position: other_workshop)
    end

    it 'enters only the days off of the given tenant' do
      described_class.call(tenant, sunday)

      expect(WorkScheduleDay.distinct.pluck(:tenant_id)).to eq([tenant.id])
      expect(WorkScheduleDay.count).to eq(1)
    end
  end
end
