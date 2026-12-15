require 'rails_helper'

RSpec.describe JobPositionForm do
  let(:tenant) { create(:tenant) }

  describe '#save' do
    it 'creates an active job position with the normalized name' do
      form = described_class.new(tenant:, name: ' motorista   carreteiro ')

      expect { expect(form.save).to be(true) }.to change(JobPosition, :count).by(1)

      expect(JobPosition.last).to have_attributes(tenant:, name: 'MOTORISTA CARRETEIRO', area_type: 'administrative')
      expect(JobPosition.last).to be_activated
    end

    it 'creates a job position of the chosen area' do
      expect(described_class.new(tenant:, name: 'Mecânico', area_type: 'mechanic').save).to be(true)

      expect(JobPosition.last).to have_attributes(name: 'MECÂNICO', area_type: 'mechanic')
    end

    it 'saves the fixed day off of the job position and recalculates the days off' do
      form = described_class.new(tenant:, name: 'Mecânico', fixed_day_off_type: 'saturday')

      expect { expect(form.save).to be(true) }.to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob).with(tenant.id)

      expect(JobPosition.last).to have_attributes(name: 'MECÂNICO', fixed_day_off_type: 'saturday')
    end

    it 'saves a blank fixed day off as none without recalculating the days off' do
      form = described_class.new(tenant:, name: 'Mecânico', fixed_day_off_type: '')

      expect { expect(form.save).to be(true) }.not_to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob)

      expect(JobPosition.last.fixed_day_off_type).to be_nil
    end

    it 'rejects Sunday as the fixed day off' do
      form = described_class.new(tenant:, name: 'Mecânico', fixed_day_off_type: 'sunday')

      expect { expect(form.save).to be_falsey }.not_to change(JobPosition, :count)
      expect(form.errors.full_messages).to eq(['Folga fixa não está incluído na lista'])
    end

    it 'rejects a job position without an area' do
      form = described_class.new(tenant:, name: 'Mecânico', area_type: '')

      expect { expect(form.save).to be_falsey }.not_to change(JobPosition, :count)
      expect(form.errors.full_messages).to eq(['Função não pode ficar em branco'])
    end

    it 'rejects an unknown area' do
      form = described_class.new(tenant:, name: 'Mecânico', area_type: 'pilot')

      expect { expect(form.save).to be_falsey }.not_to change(JobPosition, :count)
      expect(form.errors.full_messages).to eq(['Função não está incluído na lista'])
    end

    it 'rejects a job position without a name' do
      form = described_class.new(tenant:, name: ' ')

      expect { expect(form.save).to be_falsey }.not_to change(JobPosition, :count)
      expect(form.errors.full_messages).to eq(['Nome não pode ficar em branco'])
    end

    context 'when the name is already registered' do
      before do
        create(:job_position, tenant:, name: 'MOTORISTA')
        create(:job_position, name: 'MECÂNICO')
      end

      it 'rejects the same name in the tenant' do
        form = described_class.new(tenant:, name: 'Motorista')

        expect { expect(form.save).to be_falsey }.not_to change(JobPosition, :count)
        expect(form.errors.full_messages).to eq(['Nome já está em uso'])
      end

      it 'accepts a name registered only in another tenant' do
        expect(described_class.new(tenant:, name: 'Mecânico').save).to be(true)
      end
    end

    context 'when the job position is edited' do
      let!(:job_position) { create(:job_position, tenant:, name: 'MOTORISTA') }

      it 'keeps its own name available and renames it' do
        form = described_class.for_job_position(job_position)

        expect(form.save).to be(true)

        form.assign_attributes(name: 'motorista carreteiro', area_type: 'driver', active: false)

        expect(form.save).to be(true)
        expect(job_position.reload).to have_attributes(name: 'MOTORISTA CARRETEIRO', area_type: 'driver')
        expect(job_position).not_to be_activated
      end

      it 'recalculates the days off when the fixed day off changes' do
        form = described_class.for_job_position(job_position)
        form.assign_attributes(fixed_day_off_type: 'friday')

        expect { expect(form.save).to be(true) }.to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob).with(tenant.id)
        expect(job_position.reload.fixed_day_off_type).to eq('friday')
      end

      it 'deactivates the job position' do
        expect(described_class.for_job_position(job_position).save_activation(false)).to be(true)
        expect(job_position.reload).not_to be_activated
      end
    end

    context 'when the edited job position has a fixed day off' do
      let!(:job_position) { create(:job_position, tenant:, name: 'MOTORISTA', fixed_day_off_type: 'friday') }

      it 'recalculates the days off when the fixed day off is removed' do
        form = described_class.for_job_position(job_position)
        form.assign_attributes(fixed_day_off_type: '')

        expect { expect(form.save).to be(true) }.to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob).with(tenant.id)
        expect(job_position.reload.fixed_day_off_type).to be_nil
      end

      it 'does not recalculate the days off when the fixed day off is kept' do
        form = described_class.for_job_position(job_position)
        form.assign_attributes(name: 'Motorista Carreteiro')

        expect { expect(form.save).to be(true) }.not_to have_enqueued_job(WorkSchedules::RecalculateFixedDaysOffJob)
        expect(job_position.reload).to have_attributes(name: 'MOTORISTA CARRETEIRO', fixed_day_off_type: 'friday')
      end
    end
  end
end
