class EmptyLegReviewForm < BaseForm
  attribute :decision_type, :string
  attribute :reason, :string

  enum :decision_type, EmptyLegReview::DECISIONS

  attr_accessor :empty_leg, :user

  before_validation { self.reason = reason.to_s.strip }

  validates :decision_type, inclusion: { in: EmptyLegReview::DECISIONS.map(&:to_s), message: :blank }
  validates :reason, presence: true, length: { maximum: EmptyLegReview::REASON_MAX_LENGTH }
  validate :empty_leg_must_be_pending_review

  def submit
    EmptyLegs::ReviewCommand.call(empty_leg, decision_type:, reason:, user:)
  end

  private

  def empty_leg_must_be_pending_review
    errors.add(:base, :not_pending_review) unless empty_leg.pending_review?
  end
end
