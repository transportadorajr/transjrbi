require 'rails_helper'

RSpec.describe Evolution::UpdateConnectionJob do
  let!(:account) { create(:evolution_account) }

  it 'updates the connection of the account' do
    described_class.perform_now(account, { 'data' => { 'state' => 'open' } })

    expect(account.reload).to be_connection_open
  end
end
