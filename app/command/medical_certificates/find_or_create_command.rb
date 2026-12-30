module MedicalCertificates
  class FindOrCreateCommand
    class << self
      def call(work_schedule_day)
        new(work_schedule_day).call
      end
    end

    def initialize(work_schedule_day)
      @work_schedule_day = work_schedule_day
    end

    def call
      employee.with_lock do
        work_schedule_day.reload.medical_certificate || create_for_period
      end
    end

    private

    attr_reader :work_schedule_day

    delegate :employee, :tenant, to: :work_schedule_day

    def create_for_period
      certificate = tenant.medical_certificates.create!(employee:)
      period_days.each { |day| day.update!(medical_certificate: certificate) }
      work_schedule_day.reload.medical_certificate
    end

    def period_days
      days = employee.work_schedule_days.leave.medical_certificate.where(medical_certificate_id: nil).order(:date)

      days.slice_when { |previous, current| previous.date + 1 != current.date }.find { |period| period.include?(work_schedule_day) }
    end
  end
end
