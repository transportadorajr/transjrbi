require 'net/imap'

module Atua
  class MailboxClient
    HOST = 'imap.gmail.com'.freeze
    PORT = 993
    FOLDER = 'INBOX'.freeze
    OPEN_TIMEOUT = 15
    READ_TIMEOUT = 60
    BODY_FIELD = 'BODY[]'.freeze
    BODY_REQUEST = 'BODY.PEEK[]'.freeze
    DATE_FIELD = 'INTERNALDATE'.freeze
    NETWORK_ERRORS = [Net::IMAP::Error, Timeout::Error, SystemCallError, IOError, SocketError, OpenSSL::SSL::SSLError].freeze

    class << self
      def for(tenant)
        account = tenant.atua_account
        raise ConfigurationError, I18n.t('atua.errors.mailbox_not_configured') unless account&.mailbox_configured?

        new(address: account.mailbox_address, password: account.mailbox_password, sender: account.mailbox_sender)
      end
    end

    def initialize(address:, password:, sender:)
      @address = address
      @password = password
      @sender = sender.downcase
    end

    def latest_message(since:)
      Timeout.timeout(READ_TIMEOUT) do
        connect { |imap| find_message(imap, since.change(usec: 0)) }
      end
    rescue *NETWORK_ERRORS => e
      raise MailboxError, I18n.t('atua.errors.mailbox_unavailable', reason: e.class.name)
    end

    def inspect
      "#<#{self.class.name}>"
    end

    private

    attr_reader :address, :password, :sender

    def connect
      imap = Net::IMAP.new(HOST, port: PORT, ssl: true, open_timeout: OPEN_TIMEOUT)
      authenticate(imap)
      imap.examine(FOLDER)

      yield imap
    ensure
      imap&.disconnect
    end

    def authenticate(imap)
      imap.login(address, password)
    rescue Net::IMAP::NoResponseError
      raise MailboxAuthenticationError, I18n.t('atua.errors.mailbox_authentication')
    end

    def find_message(imap, since)
      ids = imap.uid_search(['FROM', sender, 'SINCE', Net::IMAP.format_date(since.to_date - 1)])
      return if ids.empty?

      recent = imap.uid_fetch(ids.to_a, [DATE_FIELD]).to_a.select { |data| received_at(data) >= since }

      recent.sort_by { |data| received_at(data) }.reverse_each do |data|
        message = fetch_message(imap, data)
        return message if message
      end

      nil
    end

    def fetch_message(imap, data)
      body = imap.uid_fetch(data.attr['UID'], [BODY_REQUEST])&.first&.attr&.fetch(BODY_FIELD, nil)
      return if body.nil?

      mail = Mail.new(body)
      return unless Array(mail.from).any? { |from| from.casecmp?(sender) }

      MailboxMessage.new(sender:, subject: mail.subject.to_s, text: text_of(mail), received_at: received_at(data))
    end

    def received_at(data)
      Net::IMAP.decode_datetime(data.attr[DATE_FIELD])
    end

    def text_of(mail)
      part = mail.text_part || mail.html_part || mail
      content = part.decoded
      return content.squish unless part.mime_type == 'text/html'

      Nokogiri::HTML(content).tap { |document| document.css('style, script').remove }.text.squish
    end
  end
end
