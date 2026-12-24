module Whatsapp
  class ConversationsController < BaseController
    layout 'turbo_rails/frame'

    before_action :authorize_conversations!
    before_action :no_store
    before_action :require_turbo_request

    def index
      return if request.format.turbo_stream?

      @filter_form = ConversationFilterForm.new(filter_params)
      return if @filter_form.invalid?

      inbox = Inbox.new(current_tenant, filter_form: @filter_form)
      @page = listing_page(inbox.latest_messages)
      @conversations = inbox.conversations(@page)
    end

    def show
      @conversation = Inbox.new(current_tenant).find(params.expect(:id))
      @before = @conversation.find_message(params[:before]) if params[:before]
      @page = @conversation.page(before: @before)
    end

    private

    def authorize_conversations!
      authorize!(:read, :whatsapp_conversations)
    end

    def require_turbo_request
      redirect_to root_path unless turbo_frame_request? || request.format.turbo_stream?
    end

    def filter_params
      params.permit(:search, :start_date, :end_date, :with_error)
    end
  end
end
