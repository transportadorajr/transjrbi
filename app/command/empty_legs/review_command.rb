module EmptyLegs
  class ReviewCommand
    class << self
      def call(empty_leg, decision_type:, reason:, user:)
        new(empty_leg, decision_type:, reason:, user:).call
      end
    end

    def initialize(empty_leg, decision_type:, reason:, user:)
      @empty_leg = empty_leg
      @decision_type = decision_type
      @reason = reason
      @user = user
    end

    def call
      empty_leg.with_lock do
        next empty_leg.reviews.first unless empty_leg.pending_review?

        review = empty_leg.reviews.create!(decision_type:, reason:, user:)
        DisregardCommand.call(empty_leg.next_manifest, user) if review.disregarded?
        review
      end
    end

    private

    attr_reader :empty_leg, :decision_type, :reason, :user
  end
end
