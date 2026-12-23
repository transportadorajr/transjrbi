module OpenAi
  class Account < ApplicationRecord
    PRICE_CURRENCY = :usd
    PRICED_TOKENS = 1_000_000

    belongs_to :tenant

    encrypts :api_key

    monetize :input_token_price_cents, :output_token_price_cents, with_currency: PRICE_CURRENCY, allow_nil: true

    validates :tenant_id, uniqueness: true
    validates :default_model, presence: true

    def configured?
      api_key.present?
    end

    def token_prices?
      input_token_price_cents.present? && output_token_price_cents.present?
    end

    def cost_of(input_tokens:, output_tokens:)
      return unless token_prices?

      cents = (input_tokens * BigDecimal(input_token_price_cents)) + (output_tokens * BigDecimal(output_token_price_cents))
      Money.from_cents(cents / PRICED_TOKENS, PRICE_CURRENCY)
    end
  end
end

# == Schema Information
#
# Table name: open_ai_accounts
#
#  id                       :bigint           not null, primary key
#  api_key                  :text
#  default_model            :string           default("gpt-6-luna"), not null
#  input_token_price_cents  :bigint
#  output_token_price_cents :bigint
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  tenant_id                :bigint           not null
#
# Indexes
#
#  index_open_ai_accounts_on_tenant_id  (tenant_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
