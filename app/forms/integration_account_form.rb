class IntegrationAccountForm < BaseForm
  URL_FORMAT = URI::RFC2396_PARSER.make_regexp(%w[http https])

  attr_accessor :tenant

  before_validation :normalize_fields

  class << self
    def account_class
      raise NotImplementedError
    end

    def plain_attributes
      []
    end

    def secret_attributes
      []
    end

    def permitted_attributes
      plain_attributes + secret_attributes
    end

    def for_tenant(tenant)
      account = account_class.find_or_initialize_by(tenant:)

      new(tenant:, **plain_attributes.index_with { |name| account.public_send(name) })
    end
  end

  def account
    @account ||= self.class.account_class.find_or_initialize_by(tenant:)
  end

  def stored?(attribute)
    account.public_send(attribute).present?
  end

  def submit
    account.update!(plain_values.merge(secret_values))
  end

  private

  def normalize_fields
    self.class.permitted_attributes.each { |name| public_send(:"#{name}=", public_send(name).to_s.strip) }
    self.url = url.delete_suffix('/') if respond_to?(:url)
  end

  def plain_values
    self.class.plain_attributes.index_with { |name| public_send(name).presence }
  end

  def secret_values
    self.class.secret_attributes.index_with { |name| public_send(name) }.compact_blank
  end
end
