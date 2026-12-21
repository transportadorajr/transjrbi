module Whatsapp
  class ConnectDeviceCommand
    class << self
      def call(user)
        new(user).call
      end
    end

    def initialize(user)
      @user = user
    end

    def call
      return device if device.registered?

      registration = adapter.register_device(name:, webhook_url:)
      adapter.unregister_device(registration.external_id) unless save(registration)

      device
    end

    private

    attr_reader :user

    def device
      @device ||= Device.find_by(user:) || Device.create_or_find_by!(user:, tenant: user.tenant)
    end

    def adapter
      @adapter ||= Adapter.for(user.tenant)
    end

    def save(registration)
      device.with_lock do
        device.update!(external_id: registration.external_id, api_token: registration.api_token) unless device.registered?
      end
    end

    def name
      "transjrbi-user-#{user.id}"
    end

    def webhook_url
      Rails.application.routes.url_helpers.webhooks_whatsapp_url(
        **Rails.application.config.action_mailer.default_url_options,
        host: Rails.application.config.x.app_host,
        protocol: Rails.application.config.force_ssl ? 'https' : 'http',
      )
    end
  end
end
