module Copilot
  class FaqsController < BaseController
    include Activation

    has_scope :by_text, as: :text
    has_scope :by_category, as: :category
    has_scope :by_status, as: :status

    before_action :set_faq, only: %i[edit update activate deactivate]

    def index
      authorize!(:read, :copilot_faqs)

      faqs = current_tenant.copilot_faqs
      counted_faqs = apply_scopes(faqs, params.except(:status))

      @faqs = listing_page(apply_sort(apply_scopes(faqs), :question, :id))
      @categories = faqs.categories
      @total_count = counted_faqs.count
      @active_count = counted_faqs.activated.count
      @inactive_count = counted_faqs.not_activated.count
    end

    def new
      authorize!(:create, :copilot_faqs)

      @faq_form = FaqForm.new(tenant: current_tenant)
    end

    def edit
      authorize!(:update, :copilot_faqs)

      @faq_form = FaqForm.for_faq(@faq)
    end

    def create
      authorize!(:create, :copilot_faqs)

      @faq_form = FaqForm.new(tenant: current_tenant, **faq_params)

      if @faq_form.save
        redirect_to copilot_faqs_path, notice: t('.success')
      else
        flash.now[:alert] = @faq_form.errors.full_messages.to_sentence
        render :new, status: :unprocessable_content
      end
    end

    def update
      authorize!(:update, :copilot_faqs)

      @faq_form = FaqForm.for_faq(@faq)
      @faq_form.assign_attributes(faq_params)

      if @faq_form.save
        redirect_to copilot_faqs_path, notice: t('.success')
      else
        flash.now[:alert] = @faq_form.errors.full_messages.to_sentence
        render :edit, status: :unprocessable_content
      end
    end

    private

    def authorize_activation!
      authorize!(:update, :copilot_faqs)
    end

    def activation_form
      FaqForm.for_faq(@faq)
    end

    def set_faq
      @faq = current_tenant.copilot_faqs.find(params.expect(:id))
    end

    def faq_params
      params.expect(copilot_faq: %i[question answer category active])
    end
  end
end
