module WorkSchedules
  class DestroyDayCommand
    class << self
      def call(work_schedule_day)
        new(work_schedule_day).call
      end
    end

    def initialize(work_schedule_day)
      @work_schedule_day = work_schedule_day
      @certificate = work_schedule_day.medical_certificate
    end

    def call
      return work_schedule_day.destroy! if certificate.nil?

      certificate.with_lock do
        destroy_certificate if work_schedule_day.last_of_certificate?
        work_schedule_day.destroy!
      end
    end

    private

    attr_reader :work_schedule_day, :certificate

    def destroy_certificate
      certificate.attachments.to_a.each { |attachment| Gallery::DestroyItemCommand.call(attachment, client:) }
      certificate.destroy!
    end

    def client
      @client ||= R2::Client.for(work_schedule_day.tenant)
    end
  end
end
