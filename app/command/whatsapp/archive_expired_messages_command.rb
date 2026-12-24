module Whatsapp
  class ArchiveExpiredMessagesCommand
    FOLDER = 'whatsapp_messages'.freeze
    CONTENT_TYPE = 'text/plain; charset=utf-8'.freeze
    BATCH_SIZE = 1_000

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      return if message_ids.empty?

      upload
      delete_messages

      key
    end

    private

    attr_reader :tenant

    def message_ids
      @message_ids ||= tenant.whatsapp_messages.expired.order(:sent_at, :id).ids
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
      @key ||= "#{FOLDER}/#{Time.current.strftime('%Y-%m-%d-%H%M%S')}-#{SecureRandom.hex(4)}.txt"
    end
  end
end
