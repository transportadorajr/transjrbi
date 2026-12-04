module EmptyLegs
  class DisregardCommand
    class << self
      def call(trip, user)
        new(trip, user).call
      end
    end

    def initialize(trip, user)
      @trip = trip
      @user = user
    end

    def call
      return trip if trip.empty_leg_disregarded?

      trip.update!(empty_leg_disregarded: true, empty_leg_disregarded_by: user)
      CalculateCommand.call(trip)
      ScheduleCalculationCommand.call(trip.tenant_id, trip.empty_leg_recalculation_on&.iso8601)
      trip
    end

    private

    attr_reader :trip, :user
  end
end
