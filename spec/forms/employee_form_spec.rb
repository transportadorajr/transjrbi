require 'rails_helper'

RSpec.describe EmployeeForm do
  let(:tenant) { create(:tenant) }
  let(:job_position) { create(:job_position, tenant:, name: 'MOTORISTA') }
  let(:attributes) do
    {
      tenant:, name: ' josé  da silva ', nickname: ' zé ', legal_id: '529.982.247-25', company_type: 'mm_espinola',
      registration: ' 0042 ', job_position_id: job_position.id, cost_center: ' frota ', gender_type: 'male', born_on: '1980-05-10',
      admitted_on: '2015-03-02', work_schedule_type: 'five_two'
    }
  end

  describe '#save' do
    it 'creates an employee with the normalized fields' do
      form = described_class.new(**attributes)

      expect { expect(form.save).to be(true) }.to change(Employee, :count).by(1)

      expect(Employee.last).to have_attributes(
        tenant:, name: 'JOSÉ DA SILVA', nickname: 'ZÉ', legal_id: '52998224725', company_type: 'mm_espinola',
        registration: '0042', job_position:, cost_center: 'FROTA', gender_type: 'male', born_on: Date.new(1980, 5, 10),
        admitted_on: Date.new(2015, 3, 2), first_experience_days: 45, work_schedule_type: 'five_two', driver: nil,
        workshop_employee: nil
      )
      expect(Employee.last).to be_activated
    end

    it 'saves the fixed day off of the employee and recalculates the days off' do
      form = described_class.new(**attributes, fixed_day_off_type: 'friday')

      expect { expect(form.save).to be(true) }.to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob).with(tenant.id)

      expect(Employee.last.fixed_day_off_type).to eq('friday')
    end

    it 'saves a blank fixed day off to use the one of the job position' do
      form = described_class.new(**attributes, fixed_day_off_type: '')

      expect { expect(form.save).to be(true) }.not_to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob)

      expect(Employee.last.fixed_day_off_type).to be_nil
    end

    it 'lists the employee for the shipments, keeps it when the activation changes and removes it' do
      expect(described_class.new(**attributes, in_cargo_shipments: '1').save).to be(true)
      employee = Employee.last
      expect(employee).to be_in_cargo_shipments

      expect(described_class.for_employee(employee).save_activation(false)).to be(true)
      expect(described_class.for_employee(employee).save_activation(true)).to be(true)
      expect(employee.reload).to be_in_cargo_shipments

      form = described_class.for_employee(employee)
      form.assign_attributes(in_cargo_shipments: '0')
      expect(form.save).to be(true)
      expect(employee.reload).not_to be_in_cargo_shipments
    end

    it 'rejects Sunday as the fixed day off' do
      form = described_class.new(**attributes, fixed_day_off_type: 'sunday')

      expect { expect(form.save).to be_falsey }.not_to change(Employee, :count)
      expect(form.errors.full_messages).to eq(['Folga fixa não está incluído na lista'])
    end

    it 'saves another split of the experience period' do
      form = described_class.new(**attributes, first_experience_days: '30')

      expect { expect(form.save).to be(true) }.to change(Employee, :count).by(1)
      expect(Employee.last).to have_attributes(first_experience_days: 30, second_experience_days: 60)
      expect(form.second_experience_days).to eq(60)
    end

    it 'accepts a first period that covers the whole experience' do
      form = described_class.new(**attributes, first_experience_days: '90')

      expect { expect(form.save).to be(true) }.to change(Employee, :count).by(1)
      expect(Employee.last.second_experience_days).to eq(0)
    end

    it 'rejects a first experience period out of the 90 days' do
      { '0' => 'deve ser maior que 0', '91' => 'deve ser menor ou igual a 90', '' => 'não é um número' }.each do |days, message|
        form = described_class.new(**attributes, first_experience_days: days)

        expect { expect(form.save).to be_falsey }.not_to change(Employee, :count)
        expect(form.errors.full_messages).to eq(["1º período de experiência (dias) #{message}"])
      end
    end

    it 'rejects an employee without the required fields' do
      form = described_class.new(tenant:, name: ' ', legal_id: '', company_type: '', gender_type: '', work_schedule_type: '')

      expect { expect(form.save).to be_falsey }.not_to change(Employee, :count)
      expect(form.errors.full_messages).to contain_exactly(
        'Nome não pode ficar em branco', 'CPF não pode ficar em branco', 'Empresa não pode ficar em branco',
        'Sexo não pode ficar em branco', 'Escala não pode ficar em branco'
      )
    end

    it 'rejects an invalid CPF' do
      %w[529.982.247-24 111.111.111-11 1234].each do |legal_id|
        form = described_class.new(**attributes, legal_id:)

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['CPF não é válido'])
      end
    end

    it 'rejects an admission before the birth date' do
      form = described_class.new(**attributes, admitted_on: '1979-01-01')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Data de admissão deve ser posterior à data de nascimento'])
    end

    context 'when a transport document carries the CPF' do
      before { create(:atua_transport_document, tenant:, driver_code: 321, driver_document_digits: '52998224725') }

      it 'links the driver of the CPF found in the transport documents' do
        described_class.new(**attributes).save

        expect(Employee.last.driver_code).to eq(321)
      end
    end

    context 'when the tenant has a workshop employee' do
      let!(:mechanic) { create(:workshop_employee, tenant:) }

      it 'links the workshop employee' do
        expect(described_class.new(**attributes, workshop_employee_id: mechanic.id).save).to be(true)
        expect(Employee.last.workshop_employee).to eq(mechanic)
      end
    end

    context 'when the CPF is already registered' do
      before { create(:employee, tenant:, legal_id: '52998224725') }

      it 'rejects a CPF already registered' do
        form = described_class.new(**attributes)

        expect { expect(form.save).to be_falsey }.not_to change(Employee, :count)
        expect(form.errors.full_messages).to eq(['CPF já está cadastrado em outro funcionário'])
      end
    end

    context 'when the workshop employee is unavailable' do
      let!(:linked) { create(:workshop_employee, tenant:) }
      let!(:stranger) { create(:workshop_employee) }

      before { create(:employee, tenant:, legal_id: '11144477735', workshop_employee: linked) }

      it 'rejects a workshop employee linked to another employee or from another tenant' do
        [linked, stranger].each do |workshop_employee|
          form = described_class.new(**attributes, workshop_employee_id: workshop_employee.id)

          expect(form.save).to be_falsey
          expect(form.errors.full_messages).to eq(['Funcionário da oficina não é válido'])
        end
      end
    end

    context 'when the job position is unavailable' do
      let!(:inactive) { create(:job_position, tenant:, activated: false) }
      let!(:stranger) { create(:job_position) }

      it 'rejects an inactive job position or one from another tenant' do
        [inactive, stranger].each do |unavailable|
          form = described_class.new(**attributes, job_position_id: unavailable.id)

          expect(form.save).to be_falsey
          expect(form.errors.full_messages).to eq(['Cargo não é válido'])
        end
      end
    end

    context 'when the employee keeps an inactive job position' do
      let!(:inactive) { create(:job_position, tenant:, activated: false) }
      let!(:employee) { create(:employee, tenant:, legal_id: '52998224725', job_position: inactive) }

      it 'keeps the job position on the edit' do
        form = described_class.for_employee(employee)
        form.assign_attributes(nickname: 'Zé')

        expect(form.save).to be(true)
        expect(employee.reload).to have_attributes(nickname: 'ZÉ', job_position: inactive)
      end
    end

    context 'when the employee is edited' do
      let!(:mechanic) { create(:workshop_employee, tenant:) }
      let!(:employee) { create(:employee, tenant:, legal_id: '52998224725', workshop_employee: mechanic) }

      it 'keeps its own CPF and workshop employee available' do
        form = described_class.for_employee(employee)
        form.assign_attributes(name: 'José Novo', work_schedule_type: 'not_scheduled')

        expect(form.save).to be(true)
        expect(employee.reload).to have_attributes(name: 'JOSÉ NOVO', work_schedule_type: 'not_scheduled', workshop_employee: mechanic)
      end

      it 'recalculates the days off when the employee gets a fixed day off' do
        form = described_class.for_employee(employee)
        form.assign_attributes(fixed_day_off_type: 'tuesday')

        expect { expect(form.save).to be(true) }.to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob).with(tenant.id)
        expect(employee.reload.fixed_day_off_type).to eq('tuesday')
      end

      it 'does not recalculate the days off when the fixed day off is unchanged' do
        form = described_class.for_employee(employee)
        form.assign_attributes(name: 'José Novo')

        expect { expect(form.save).to be(true) }.not_to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob)
      end

      it 'deactivates the employee' do
        expect(described_class.for_employee(employee).save_activation(false)).to be(true)
        expect(employee.reload).not_to be_activated
      end
    end

    context 'when the tenant has a job position with a fixed day off' do
      let!(:workshop) { create(:job_position, tenant:, name: 'MECÂNICO', fixed_day_off_type: 'saturday') }
      let!(:employee) { create(:employee, tenant:, legal_id: '52998224725', job_position:) }

      it 'recalculates the days off when the employee moves to that job position' do
        form = described_class.for_employee(employee)
        form.assign_attributes(job_position_id: workshop.id)

        expect { expect(form.save).to be(true) }.to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob).with(tenant.id)
        expect(employee.reload.job_position).to eq(workshop)
      end
    end

    context 'when the employee is in a job position with a fixed day off' do
      let!(:workshop) { create(:job_position, tenant:, name: 'MECÂNICO', fixed_day_off_type: 'saturday') }
      let!(:employee) { create(:employee, tenant:, legal_id: '52998224725', job_position: workshop) }

      it 'does not recalculate the days off when the own fixed day off matches the one of the job position' do
        form = described_class.for_employee(employee)
        form.assign_attributes(fixed_day_off_type: 'saturday')

        expect { expect(form.save).to be(true) }.not_to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob)
        expect(employee.reload.fixed_day_off_type).to eq('saturday')
      end
    end

    context 'when the employee has a fixed day off of their own' do
      let!(:employee) { create(:employee, tenant:, legal_id: '52998224725', job_position:, fixed_day_off_type: 'tuesday') }

      it 'recalculates the days off when the employee loses the fixed day off' do
        form = described_class.for_employee(employee)
        form.assign_attributes(fixed_day_off_type: '')

        expect { expect(form.save).to be(true) }.to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob).with(tenant.id)
        expect(employee.reload.fixed_day_off_type).to be_nil
      end
    end
  end
end
