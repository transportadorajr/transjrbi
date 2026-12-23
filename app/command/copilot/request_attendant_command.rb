module Copilot
  class RequestAttendantCommand
    PERIOD = 1.hour
    REASON_LIMIT = 300
    BRAZILIAN_PHONE = /\A55(\d{2})(\d{4,5})(\d{4})\z/

    class << self
      def call(contact, reason: nil)
        new(contact, reason:).call
      end
    end

    def initialize(contact, reason: nil)
      @contact = contact
      @reason = reason.to_s.squish.truncate(REASON_LIMIT).presence
    end

    def call
      conversation.with_lock do
        next { status: :already_requested } if conversation.attendant_requested_at&.after?(PERIOD.ago)
        next unavailable if attendants.empty?

        conversation.update!(attendant_requested_at: Time.current)
        attendants.each { |attendant| notify(attendant) }

        { status: :requested }
      end
    end

    private

    attr_reader :contact, :reason

    delegate :tenant, to: :contact

    def conversation
      @conversation ||= contact.conversations.order(:last_activity_at, :id).last
    end

    def attendants
      @attendants ||= tenant.copilot_contacts.activated.profile_administrative.where.not(id: contact.id)
        .preload(:employee, driver: :employee).order(:id).select(&:data_access?)
    end

    def unavailable
      error = AttendantUnavailableError.new(I18n.t('copilot.errors.attendant_unavailable', tenant: tenant.trade_name))
      Rails.error.report(error, severity: :error, context: { tenant_id: tenant.id })

      { status: :unavailable }
    end

    def notify(attendant)
      Whatsapp::SendMessageJob.perform_later(
        phone: international(attendant.phone), text:, tenant_id: tenant.id, provider: Whatsapp::Adapter::EVOLUTION.to_s,
      )
    end

    def text
      @text ||= I18n.t(
        'copilot.attendant.notification',
        name: contact.name, profile: I18n.t("enums.copilot/contact.profile_type.#{contact.profile_type}"),
        phone: international(contact.phone.sub(BRAZILIAN_PHONE, '55 \1 \2-\3')), reason: reason || I18n.t('copilot.attendant.no_reason')
      )
    end

    def international(phone)
      "#{Contact::INTERNATIONAL_PREFIX}#{phone}"
    end
  end
end
