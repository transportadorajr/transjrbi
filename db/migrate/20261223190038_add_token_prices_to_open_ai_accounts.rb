class AddTokenPricesToOpenAiAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :open_ai_accounts, :input_token_price_cents, :bigint
    add_column :open_ai_accounts, :output_token_price_cents, :bigint
  end
end
