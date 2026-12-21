class AddConnectionToEvolutionAccounts < ActiveRecord::Migration[8.1]
  def change
    create_enum :evolution_account_connection_status_type, %w[connecting open closed]

    change_table :evolution_accounts, bulk: true do |t|
      t.enum :connection_status_type, enum_type: :evolution_account_connection_status_type
      t.datetime :connection_changed_at
      t.datetime :connection_lost_at
      t.datetime :connection_reported_at
    end
  end
end
