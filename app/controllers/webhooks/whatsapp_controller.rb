module Webhooks
  class WhatsappController < ActionController::API
    include ActionController::HttpAuthentication::Token::ControllerMethods

    MESSAGE_EVENT = 'message'.freeze

    wrap_parameters false

    before_action :authenticate

    def create
      ::Whatsapp::ReceiveMessageJob.perform_later(message_params.to_h, client_id: params[:clientId].to_s.presence) if params[:event] == MESSAGE_EVENT

      head :ok
    end

    private

    def authenticate
      authenticate_or_request_with_http_token do |token|
        ActiveSupport::SecurityUtils.secure_compare(token, ::Whatsapp.webhook_token)
      end
    end

    def message_params
      params.expect(data: %i[id from phone pushName type text timestamp])
    end
  end
end
