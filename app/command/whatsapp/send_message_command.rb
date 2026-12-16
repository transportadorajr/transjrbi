module Whatsapp
  class SendMessageCommand
    CONTENT_TYPE = 'conversation'.freeze
    COUNTRY_CODE = '55'.freeze
    INTERNATIONAL_PREFIX = '+'.freeze
    NATIONAL_LENGTHS = (10..11)
    COUNTRY_LENGTHS = (12..13)
    INTERNATIONAL_LENGTHS = (8..15)

    class << self
      def call(phone:, text:, device: nil, tenant: nil)
        new(phone:, text:, device:, tenant:).call
      end
    end

    def initialize(phone:, text:, device: nil, tenant: nil)
      @device = device
      @tenant = device&.tenant || tenant
      @phone = phone.to_s.strip
      @text = text.to_s.strip
    end

    def call
      raise InvalidMessageError, I18n.t('whatsapp.errors.blank_text') if text.empty?

      raise DisconnectedDeviceError, I18n.t('whatsapp.errors.disconnected_device') if device && !device.registered?

      result = client.send_message(phone: recipient, text:)
      Message.sent.create!(device:, phone: recipient, body: text, content_type: CONTENT_TYPE, sent_at: Time.current)

      result
    end

    private

    attr_reader :phone, :text, :device, :tenant

    def client
      Client.for(tenant, device:)
    end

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
