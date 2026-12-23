module Atua
  class WaitVerificationMessageCommand
    ATTEMPTS = 12
    INTERVAL = 10

    class << self
      def call(tenant, since:, client: nil)
        new(tenant, since:, client:).call
      end
    end

    def initialize(tenant, since:, client: nil)
      @tenant = tenant
      @since = since
      @client = client
    end

    def call
      ATTEMPTS.times do |attempt|
        pause if attempt.positive?

        message = client.latest_message(since:)
        return message if message
      end

      nil
    end

    private

    attr_reader :tenant, :since

    def client
      @client ||= MailboxClient.for(tenant)
    end

    def pause
      sleep(INTERVAL)
    end
  end
end
