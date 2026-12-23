require 'rails_helper'

RSpec.describe OpenAi::Account do
  it 'is configured only with the api key' do
    expect(build(:open_ai_account)).to be_configured
    expect(build(:open_ai_account, api_key: nil)).not_to be_configured
  end

  it 'uses the cheapest model by default' do
    expect(create(:open_ai_account).reload.default_model).to eq('gpt-6-luna')
  end

  it 'has the token prices only when both are set, in dollars' do
    account = build(:open_ai_account, input_token_price_cents: 25, output_token_price_cents: 200)

    expect(account).to be_token_prices
    expect(account.output_token_price).to eq(Money.from_cents(200, 'USD'))
    expect(build(:open_ai_account)).not_to be_token_prices
    expect(build(:open_ai_account, input_token_price_cents: 25)).not_to be_token_prices
  end

  it 'estimates the cost from the price of a million tokens of each kind' do
    account = build(:open_ai_account, input_token_price_cents: 25, output_token_price_cents: 200)

    expect(account.cost_of(input_tokens: 2_000_000, output_tokens: 500_000)).to eq(Money.from_cents(150, 'USD'))
    expect(build(:open_ai_account).cost_of(input_tokens: 1, output_tokens: 1)).to be_nil
  end

  it 'requires a model' do
    expect(build(:open_ai_account, default_model: nil)).not_to be_valid
  end

  it 'allows a single account per tenant' do
    account = create(:open_ai_account)

    expect(build(:open_ai_account, tenant: account.tenant)).not_to be_valid
  end

  it 'stores the api key encrypted' do
    account = create(:open_ai_account, api_key: 'tenant-key')

    expect(described_class.connection.select_value("SELECT api_key FROM open_ai_accounts WHERE id = #{account.id}")).not_to include('tenant-key')
  end
end
