class EmptyLegReviewsController < BaseController
  include ReturnPath

  def new
    authorize!(:update, :empty_legs)

    @review_form = EmptyLegReviewForm.new(empty_leg:)

    render formats: :turbo_stream
  end

  def create
    authorize!(:update, :empty_legs)

    @review_form = EmptyLegReviewForm.new(empty_leg:, user: current_user, **review_params)

    if @review_form.save
      redirect_to reviewed_path, notice: t(@review_form.decision_type, scope: 'empty_leg_reviews.create')
    else
      render formats: :turbo_stream, status: :unprocessable_content
    end
  end

  private

  def empty_leg
    @empty_leg ||= current_tenant.empty_legs.find(params.expect(:empty_leg_id))
  end

  def reviewed_path
    return empty_leg_path(empty_leg, return_to: params[:return_to].presence) if @review_form.decision_type_confirmed?

    return_path(empty_legs_path)
  end

  def review_params
    params.expect(empty_leg_review: %i[decision_type reason]).to_h.symbolize_keys
  end
end
