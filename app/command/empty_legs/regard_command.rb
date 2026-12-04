module EmptyLegs
  class RegardCommand
    class << self
      def call(trip)
        new(trip).call
      end
    end

    def initialize(trip)
      @trip = trip
    end

    def call
      return trip unless trip.empty_leg_disregarded?

      trip.update!(empty_leg_disregarded: false, empty_leg_disregarded_by: nil)
      ScheduleCalculationCommand.call(trip.tenant_id, trip.empty_leg_recalculation_on&.iso8601)
      trip
    end

    private

    attr_reader :trip
  end
end
