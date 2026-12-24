module Whatsapp
  class ArchiveExpiredMessagesCommand
    FOLDER = 'whatsapp_messages'.freeze
    CONTENT_TYPE = 'text/plain; charset=utf-8'.freeze
    BATCH_SIZE = 1_000
    DIGEST_LENGTH = 16

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      return if expired_messages.empty?

      upload
      delete_messages

      key
    end

    private

    attr_reader :tenant

    def expired_messages
      @expired_messages ||= tenant.whatsapp_messages.expired.order(:sent_at, :id).pluck(:id, :sent_at)
    end

    def message_ids
      @message_ids ||= expired_messages.map(&:first)
    end

    def upload
      Tempfile.create(FOLDER) do |file|
        BuildArchiveCommand.call(tenant, message_ids, file)
        file.rewind
        R2::Client.for(tenant).upload(key:, io: file, content_type: CONTENT_TYPE)
      end
    end

    def delete_messages
      Message.transaction { message_ids.each_slice(BATCH_SIZE) { |ids| tenant.whatsapp_messages.where(id: ids).delete_all } }
    end

    def key
      "#{FOLDER}/#{[*period, digest].join('_')}.txt"
    end

    def period
      [expired_messages.first, expired_messages.last].map { |_id, sent_at| sent_at.to_date.iso8601 }
    end

    def digest
      Digest::SHA256.hexdigest(message_ids.join(',')).first(DIGEST_LENGTH)
    end
  end
end
