module Atua
  class ScheduleImportsCommand
    class << self
      def call(report_types, start_date: nil, end_date: nil)
        new(report_types, start_date:, end_date:).call
      end
    end

    def initialize(report_types, start_date: nil, end_date: nil)
      @report_types = report_types
      @start_date = start_date
      @end_date = end_date
    end

    def call
      Atua.enabled_tenants.order(:id).flat_map do |tenant|
        scheduled_periods.filter_map do |report_type, period|
          ImportReportJob.perform_later(tenant.id, report_type.to_s, *period)
        end
      end
    end

    private

    attr_reader :report_types, :start_date, :end_date

    def scheduled_periods
      @scheduled_periods ||= report_types.filter_map do |report_type|
        period = Report.find(report_type).scheduled_period(start_date, end_date)
        [report_type, period] if period
      end
    end
  end
end
