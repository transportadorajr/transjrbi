module Whatsapp
  class SendMessageCommand
    COUNTRY_CODE = '55'.freeze
    INTERNATIONAL_PREFIX = '+'.freeze
    NATIONAL_LENGTHS = (10..11)
    COUNTRY_LENGTHS = (12..13)
    INTERNATIONAL_LENGTHS = (8..15)

    class << self
      def call(phone:, text:, device: nil, tenant: nil, delivery_id: nil, first_delivery_id: nil, provider: nil)
        new(phone:, text:, device:, tenant:, delivery_id:, first_delivery_id:, provider:).call
      end
    end

    def initialize(phone:, text:, device: nil, tenant: nil, delivery_id: nil, first_delivery_id: nil, provider: nil)
      @device = device
      @delivery_id = delivery_id
      @first_delivery_id = first_delivery_id
      @provider = provider&.to_sym
      @tenant = device&.tenant || tenant
      @phone = phone.to_s.strip
      @text = text.to_s.strip
    end

    def call
      raise InvalidMessageError, I18n.t('whatsapp.errors.blank_text') if text.empty?

      raise DisconnectedDeviceError, I18n.t('whatsapp.errors.disconnected_device') if device && !device.registered?

      Adapter.for(tenant, device:, provider:).send_message(phone: recipient, text:, delivery_id:, first_delivery_id:)
    end

    private

    attr_reader :phone, :text, :device, :tenant, :delivery_id, :first_delivery_id, :provider

    def recipient
      return digits if phone.start_with?(INTERNATIONAL_PREFIX) && INTERNATIONAL_LENGTHS.cover?(digits.size)
      return "#{COUNTRY_CODE}#{digits}" if NATIONAL_LENGTHS.cover?(digits.size)
      return digits if digits.start_with?(COUNTRY_CODE) && COUNTRY_LENGTHS.cover?(digits.size)

      raise InvalidMessageError, I18n.t('whatsapp.errors.invalid_phone')
    end

    def digits
      @digits ||= phone.gsub(/\D/, '')
    end
  end
end
