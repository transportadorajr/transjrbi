class Integration
  KEYS = %i[atua whatsapp tomtom r2 open_ai].freeze

  attr_reader :key, :account

  class << self
    def all_for(tenant)
      KEYS.map { |key| new(key, tenant.public_send(:"#{key}_account")) }
    end
  end

  def initialize(key, account)
    @key = key
    @account = account
  end

  def configured?
    account&.configured? || false
  end

  def updated_at
    account&.updated_at
  end
end
