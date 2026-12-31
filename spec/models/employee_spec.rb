require 'rails_helper'

RSpec.describe Employee do
  let(:tenant) { create(:tenant) }

  describe 'validations' do
    it 'rejects an unknown company' do
      employee = build(:employee, tenant:, company_type: 'other')

      expect(employee).not_to be_valid
      expect(employee.errors.full_messages).to eq(['Empresa não está incluído na lista'])
    end

    context 'when the tenant already has an employee with the CPF' do
      before { create(:employee, tenant:, legal_id: '52998224725') }

      it 'rejects a second employee with the same CPF in the tenant' do
        employee = build(:employee, tenant:, legal_id: '52998224725')

        expect(employee).not_to be_valid
        expect(employee.errors.full_messages).to eq(['CPF já está em uso'])
      end
    end

    context 'when another tenant has an employee with the CPF' do
      before { create(:employee, legal_id: '52998224725') }

      it 'accepts the same CPF in another tenant' do
        expect(build(:employee, tenant:, legal_id: '52998224725')).to be_valid
      end
    end

    context 'when the tenant has an employee without CPF' do
      before { create(:employee, tenant:, legal_id: nil) }

      it 'accepts another employee without CPF' do
        expect(build(:employee, tenant:, legal_id: nil)).to be_valid
      end
    end

    context 'when the driver is linked to another employee' do
      let!(:driver) { create(:driver, tenant:) }

      before { create(:employee, tenant:, legal_id: '52998224725', driver:) }

      it 'rejects a driver already linked to another employee' do
        employee = build(:employee, tenant:, legal_id: '11144477735', driver:)

        expect(employee).not_to be_valid
        expect(employee.errors.full_messages).to eq(['Motorista no Atua já está em uso'])
      end
    end
  end

  describe 'scopes' do
    let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', nickname: 'NINA', legal_id: '52998224725', company_type: 'mme') }
    let!(:jose) do
      create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '11144477735', work_schedule_type: 'not_scheduled', activated: false)
    end

    it 'filters by name or nickname' do
      expect(described_class.by_name('nin')).to eq([ana])
      expect(described_class.by_name('silva')).to eq([jose])
    end

    it 'filters by company, schedule and status' do
      expect(described_class.by_company_type('mme')).to eq([ana])
      expect(described_class.by_work_schedule_type('not_scheduled')).to eq([jose])
      expect(described_class.by_status('active')).to eq([ana])
      expect(described_class.by_status('deactivated')).to eq([jose])
    end

    context 'when the employees have job positions of different areas' do
      let!(:mechanic) { create(:job_position, tenant:, name: 'MECÂNICO', area_type: 'mechanic') }
      let!(:clerk) { create(:job_position, tenant:, name: 'AUXILIAR ADMINISTRATIVO') }

      before do
        ana.update!(job_position: mechanic)
        jose.update!(job_position: clerk)
      end

      it 'filters by the area of the job position' do
        expect(described_class.by_area_type('mechanic')).to eq([ana])
        expect(described_class.by_area_type('administrative')).to eq([jose])
        expect(described_class.by_area_type('driver')).to be_empty
      end
    end
  end

  describe '.cargo_shipment_staff' do
    let!(:office) { create(:job_position, tenant:, area_type: 'administrative') }
    let!(:clerk) { create(:employee, tenant:, name: 'ANA', legal_id: nil, job_position: office) }
    let!(:driver) do
      create(:employee, tenant:, name: 'BETO', legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'driver'))
    end

    context 'when only another tenant has a listed employee' do
      before { create(:employee, legal_id: nil, in_cargo_shipments: true) }

      it 'brings every active administrative employee' do
        expect(tenant.employees.cargo_shipment_staff).to eq([clerk])
      end
    end

    context 'when the tenant has listed employees' do
      before do
        driver.update!(in_cargo_shipments: true)
        create(:employee, tenant:, legal_id: nil, job_position: office, in_cargo_shipments: true, activated: false)
        create(:employee, tenant:, legal_id: nil, job_position: office, in_cargo_shipments: true, dismissed_on: Date.yesterday)
      end

      it 'brings only the active listed ones, of any area' do
        expect(tenant.employees.cargo_shipment_staff).to eq([driver])
      end
    end
  end

  describe '.scheduled_in' do
    let(:week) { Date.new(2026, 11, 22)..Date.new(2026, 11, 28) }
    let!(:scheduled) { create(:employee, tenant:, legal_id: '52998224725', admitted_on: Date.new(2020, 1, 6)) }
    let!(:without_admission) { create(:employee, tenant:, legal_id: '11144477735') }

    before do
      create(:employee, tenant:, legal_id: '39053344705', admitted_on: Date.new(2026, 11, 29))
      create(:employee, tenant:, legal_id: '86288366757', work_schedule_type: 'not_scheduled')
      create(:employee, tenant:, legal_id: '71428793860', activated: false)
    end

    it 'keeps the active 5x2 employees admitted until the end of the period' do
      expect(described_class.scheduled_in(week)).to contain_exactly(scheduled, without_admission)
    end
  end

  describe '.without_life_insurance' do
    let!(:insured) { create(:employee, tenant:, legal_id: '52998224725') }
    let!(:uninsured) { create(:employee, tenant:, legal_id: '11144477735') }
    let!(:excluded) { create(:employee, tenant:, legal_id: '39053344705') }
    let!(:included_later) { create(:employee, tenant:, legal_id: '86288366757') }

    before do
      create(:life_insurance, employee: insured)
      create(:life_insurance, employee: excluded, excluded_on: Date.new(2026, 11, 1))
      create(:life_insurance, employee: included_later, included_on: Date.new(2026, 12, 1))
      create(:employee, tenant:, legal_id: '71428793860', activated: false)
    end

    it 'lists the active employees not covered on the date' do
      expect(described_class.without_life_insurance(Date.new(2026, 11, 24))).to contain_exactly(uninsured, excluded, included_later)
      expect(described_class.without_life_insurance(Date.new(2026, 10, 31))).to contain_exactly(uninsured, included_later)
      expect(described_class.without_life_insurance(Date.new(2026, 12, 1))).to contain_exactly(uninsured, excluded)
    end
  end

  describe 'fixed day off' do
    let(:workshop) { create(:job_position, tenant:, name: 'MECÂNICO', fixed_day_off_type: 'saturday') }
    let(:office) { create(:job_position, tenant:, name: 'AUXILIAR') }
    let!(:own) { create(:employee, tenant:, legal_id: '52998224725', job_position: office, fixed_day_off_type: 'wednesday') }
    let!(:inherited) { create(:employee, tenant:, legal_id: '11144477735', job_position: workshop) }
    let!(:overridden) { create(:employee, tenant:, legal_id: '39053344705', job_position: workshop, fixed_day_off_type: 'monday') }
    let!(:without) { create(:employee, tenant:, legal_id: '86288366757', job_position: office) }

    before { create(:employee, tenant:, legal_id: '71428793860') }

    it 'rejects Sunday as the fixed day off' do
      expect(build(:employee, tenant:, legal_id: nil, fixed_day_off_type: 'sunday')).not_to be_valid
    end

    it 'takes the fixed day off of the employee before the one of the job position' do
      expect([own, inherited, overridden, without].map(&:effective_fixed_day_off_type)).to eq(['wednesday', 'saturday', 'monday', nil])
    end

    it 'finds the fixed day off in the week starting on the Sunday' do
      sunday = Date.new(2026, 12, 6)

      expect([own, inherited, overridden, without].map { |employee| employee.fixed_day_off_on(sunday) })
        .to eq([Date.new(2026, 12, 9), Date.new(2026, 12, 12), Date.new(2026, 12, 7), nil])
    end

    it 'lists the employees with a fixed day off of their own or of the job position' do
      expect(described_class.with_fixed_day_off).to contain_exactly(own, inherited, overridden)
    end
  end

  describe '#sunday_off_interval' do
    it 'gives a Sunday off every 15 days to women and every 28 days to men' do
      expect(build(:employee, gender_type: 'female').sunday_off_interval).to eq(15.days)
      expect(build(:employee, gender_type: 'male').sunday_off_interval).to eq(28.days)
    end
  end

  describe 'experience periods' do
    it 'splits the 90 days of experience into 45 + 45 days by default' do
      employee = build(:employee, admitted_on: Date.new(2026, 10, 1))

      expect(employee.first_experience_days).to eq(45)
      expect(employee.second_experience_days).to eq(45)
      expect(employee.first_experience_ends_on).to eq(Date.new(2026, 11, 14))
      expect(employee.second_experience_ends_on).to eq(Date.new(2026, 12, 29))
    end

    it 'calculates the second period from the first one' do
      employee = build(:employee, admitted_on: Date.new(2026, 10, 1), first_experience_days: 30)

      expect(employee.second_experience_days).to eq(60)
      expect(employee.first_experience_ends_on).to eq(Date.new(2026, 10, 30))
      expect(employee.second_experience_ends_on).to eq(Date.new(2026, 12, 29))
    end

    it 'has no second period when the first one covers the 90 days' do
      employee = build(:employee, admitted_on: Date.new(2026, 10, 1), first_experience_days: 90)

      expect(employee.second_experience_days).to eq(0)
      expect(employee.first_experience_ends_on).to eq(Date.new(2026, 12, 29))
      expect(employee.second_experience_ends_on).to be_nil
    end

    it 'tells whether the experience is still running on the date' do
      employee = build(:employee, admitted_on: Date.new(2026, 10, 1))

      expect(employee.experience_status(Date.new(2026, 12, 29))).to eq(:in_progress)
      expect(employee.experience_status(Date.new(2026, 12, 30))).to eq(:finished)
      expect(build(:employee, admitted_on: nil).experience_status).to be_nil
    end
  end

  describe '.experience_ending' do
    let!(:first_ending) { create(:employee, tenant:, legal_id: nil, admitted_on: Date.new(2026, 10, 14)) }
    let!(:second_ending) { create(:employee, tenant:, legal_id: nil, admitted_on: Date.new(2026, 9, 1)) }
    let!(:shorter_first) { create(:employee, tenant:, legal_id: nil, admitted_on: Date.new(2026, 10, 29), first_experience_days: 30) }
    let!(:without_extension) do
      create(:employee, tenant:, legal_id: nil, admitted_on: Date.new(2026, 7, 1), first_experience_days: 90)
    end

    before do
      create(:employee, tenant:, legal_id: nil, admitted_on: Date.new(2026, 10, 1))
      create(:employee, tenant:, legal_id: nil, admitted_on: nil)
    end

    it 'lists the employees whose first or second experience period ends within 7 days' do
      expect(described_class.experience_ending(Date.new(2026, 11, 25))).to contain_exactly(first_ending, second_ending, shorter_first)
    end

    it 'lists an employee without extension only at the end of the 90 days' do
      expect(described_class.experience_ending(Date.new(2026, 8, 10))).to be_empty
      expect(described_class.experience_ending(Date.new(2026, 9, 25))).to contain_exactly(without_extension)
    end
  end

  describe 'dismissal' do
    it 'gives 10 days after the dismissal to pay the severance' do
      employee = build(:employee, dismissed_on: Date.new(2026, 11, 20))

      expect(employee).to be_dismissed
      expect(employee.severance_due_on).to eq(Date.new(2026, 11, 30))
      expect(employee.severance_status(Date.new(2026, 11, 30))).to eq(:pending)
      expect(employee.severance_status(Date.new(2026, 12, 1))).to eq(:overdue)
    end

    it 'marks the severance as paid once the payment date is set' do
      employee = build(:employee, dismissed_on: Date.new(2026, 11, 20), severance_paid_on: Date.new(2026, 12, 5))

      expect(employee.severance_status(Date.new(2026, 12, 10))).to eq(:paid)
    end

    it 'has no severance while the employee is not dismissed' do
      employee = build(:employee)

      expect(employee).not_to be_dismissed
      expect(employee.severance_due_on).to be_nil
      expect(employee.severance_status).to be_nil
    end
  end

  describe '.severance_pending' do
    let!(:unpaid) { create(:employee, tenant:, legal_id: nil, dismissed_on: Date.new(2026, 11, 20)) }

    before do
      create(:employee, tenant:, legal_id: nil, dismissed_on: Date.new(2026, 11, 2), severance_paid_on: Date.new(2026, 11, 10))
      create(:employee, tenant:, legal_id: nil)
    end

    it 'lists the dismissed employees whose severance is not paid' do
      expect(described_class.severance_pending).to contain_exactly(unpaid)
    end
  end

  describe 'third party drivers' do
    let!(:driver) { create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'driver')) }
    let!(:third_party) { create(:employee, tenant:, legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'third_party_driver')) }
    let!(:without_position) { create(:employee, tenant:, legal_id: nil) }

    it 'takes them only as drivers of the shipments, never as drivers of the fleet' do
      expect(described_class.active_shipment_drivers).to contain_exactly(driver, third_party)
      expect(described_class.active_drivers).to contain_exactly(driver)
      expect([driver, third_party, without_position].map(&:third_party_driver?)).to eq([false, true, false])
    end

    it 'keeps them out of the staff, the days off and the life insurance' do
      expect(described_class.staff).to contain_exactly(driver, without_position)
      expect(described_class.scheduled_in(Date.current.all_week)).to contain_exactly(driver, without_position)
      expect(described_class.without_life_insurance).to contain_exactly(driver, without_position)
    end
  end

  describe '#driver_code' do
    let!(:driver) { create(:driver, tenant:, code: 4321) }

    it 'returns the Atua code of the linked driver' do
      expect(build(:employee, tenant:, driver:).driver_code).to eq(4321)
      expect(build(:employee, tenant:).driver_code).to be_nil
    end
  end

  describe '#display_name' do
    it 'prefers the nickname' do
      expect(build(:employee, name: 'JOSÉ', nickname: 'CARIOCA').display_name).to eq('CARIOCA')
      expect(build(:employee, name: 'JOSÉ', nickname: '').display_name).to eq('JOSÉ')
    end
  end

  describe '#whatsapp_contacts' do
    let!(:tenant) { create(:tenant) }
    let!(:employee) { create(:employee, tenant:, legal_id: nil, driver: create(:driver, tenant:)) }
    let!(:without_driver) { create(:employee, tenant:, legal_id: nil) }
    let!(:by_employee) { create(:copilot_contact, tenant:, employee:) }
    let!(:by_driver) { create(:copilot_contact, tenant:, profile_type: 'driver', driver: employee.driver) }
    let!(:deactivated) { create(:copilot_contact, tenant:, employee:, activated_at: nil) }
    let!(:unlinked) { create(:copilot_contact, tenant:) }

    it 'brings only the active contacts linked to the employee or to the driver' do
      expect(employee.whatsapp_contacts).to eq([by_employee, by_driver])
      expect(without_driver.whatsapp_contacts).to eq([])
    end

    it 'brings nobody while the employee is deactivated' do
      employee.update!(activated: false)

      expect(employee.whatsapp_contacts).to eq([])
    end
  end
end
