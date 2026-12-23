class AddMailboxToAtuaAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :atua_accounts, :mailbox_address, :string
    add_column :atua_accounts, :mailbox_password, :text
    add_column :atua_accounts, :mailbox_sender, :string
  end
end
