module Whatsapp
  class BuildArchiveCommand
    BATCH_SIZE = 1_000
    INDENTATION = 4

    class << self
      def call(tenant, message_ids, io)
        new(tenant, message_ids, io).call
      end
    end

    def initialize(tenant, message_ids, io)
      @tenant = tenant
      @message_ids = message_ids
      @io = io
    end

    def call
      io.puts(translate(:header, tenant: inline(tenant.trade_name), count: message_ids.size, generated_at: timestamp(Time.current)))
      written = message_ids.each_slice(BATCH_SIZE).sum { |ids| messages(ids).each { |message| write(message) }.size }
      raise IncompleteArchiveError, I18n.t('whatsapp.errors.incomplete_archive', written:, expected: message_ids.size) if written != message_ids.size

      io
    end

    private

    attr_reader :tenant, :message_ids, :io

    def messages(ids)
      tenant.whatsapp_messages.where(id: ids).preload(:copilot_message, device: :user).in_order_of(:id, ids)
    end

    def write(message)
      text = content(message)

      io.puts
      io.puts(details(message).compact.join(' | '))
      io.puts(text.indent(INDENTATION)) if text.present?
    end

    def details(message)
      [
        timestamp(message.sent_at), message.direction_type_name, detail(:status, message.status_type && message.status_type_name),
        detail(:phone, message.phone.presence || message.sender), detail(:contact, message.sender_name),
        detail(:number_owner, message.device&.user&.name), detail(:content_type, message.content_type),
        detail(:external_id, message.external_id), detail(:error, message.error_message)
      ]
    end

    def detail(key, value)
      translate(key, value: inline(value)) if value.present?
    end

    def content(message)
      transcription = message.copilot_message&.transcription.presence

      [message.body.presence, transcription && translate(:transcription, value: transcription)].compact.join("\n").gsub(/\R/, "\n")
    end

    def inline(value)
      value.to_s.squish
    end

    def timestamp(time)
      I18n.l(time, format: :archive)
    end

    def translate(key, **)
      I18n.t("whatsapp.archive.#{key}", **)
    end
  end
end
