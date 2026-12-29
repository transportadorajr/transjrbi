require 'rails_helper'

RSpec.describe MedicalCertificates::FindOrCreateCommand do
  let(:employee) { create(:employee) }

  def leave_on(day, **)
    create(:work_schedule_day, :leave, employee:, date: Date.new(2026, 11, day), **)
  end

  it 'covers the consecutive days of the leave and only them' do
    days = [leave_on(10), leave_on(11), leave_on(12)]
    appointment = leave_on(13, leave_reason_type: 'medical_appointment')
    later = leave_on(20)
    colleague = create(:work_schedule_day, :leave, employee: create(:employee, tenant: employee.tenant, legal_id: '11144477735'),
                                                   date: Date.new(2026, 11, 11))

    certificate = described_class.call(days.second)

    expect(certificate).to have_attributes(tenant: employee.tenant, employee:)
    expect(certificate.work_schedule_days).to match_array(days)
    expect([appointment, later, colleague].map { |day| day.reload.medical_certificate }).to all(be_nil)
  end

  it 'returns the same certificate when called again for any day of the period' do
    days = [leave_on(10), leave_on(11)]
    certificate = described_class.call(days.first)

    expect { expect(described_class.call(days.second)).to eq(certificate) }.not_to change(MedicalCertificate, :count)
  end

  it 'leaves the days of another certificate alone' do
    other = create(:medical_certificate, employee:)
    covered = leave_on(10, medical_certificate: other)
    day = leave_on(11)

    certificate = described_class.call(day)

    expect(certificate).not_to eq(other)
    expect(certificate.work_schedule_days).to eq([day])
    expect(covered.reload.medical_certificate).to eq(other)
  end
end
