module Webhooks
  class EvolutionController < ActionController::API
    include ActionController::HttpAuthentication::Token::ControllerMethods

    MESSAGE_EVENT = 'messages.upsert'.freeze
    CONNECTION_EVENT = 'connection.update'.freeze

    wrap_parameters false

    before_action :authenticate

    def create
      case params[:event]
      when MESSAGE_EVENT then receive_message
      when CONNECTION_EVENT then update_connection
      end

      head :ok
    end

    private

    def authenticate
      authenticate_or_request_with_http_token do |token|
        @instance = ::Evolution::Instance.for_webhook(token, instance_name: params[:instance].to_s)
      end
    end

    def payload
      request.request_parameters.to_hash
    end

    def receive_message
      message = ::Evolution::ReceivedMessage.cast(payload)
      return unless message.private_conversation?

      incoming_message = ::Whatsapp::EvolutionProvider.incoming_message(message, instance: @instance)
      ::Whatsapp::ReceiveMessageJob.perform_later(Entity.serialize(incoming_message))
    end

    def update_connection
      update = ::Evolution::ConnectionUpdate.cast(payload)

      ::Evolution::UpdateConnectionJob.perform_later(@instance.account, Entity.serialize(update.summary(@instance))) if update.status
    end
  end
end
