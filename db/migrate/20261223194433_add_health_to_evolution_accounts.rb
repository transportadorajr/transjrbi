class AddHealthToEvolutionAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :evolution_accounts, :health_failed_at, :datetime
    add_column :evolution_accounts, :health_notified_at, :datetime
  end
end
