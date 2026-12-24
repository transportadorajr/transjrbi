require 'rails_helper'

RSpec.describe Whatsapp::Account do
  it 'belongs to a tenant' do
    account = build(:whatsapp_account, tenant: nil)

    expect(account).not_to be_valid
    expect(account.errors.attribute_names).to contain_exactly(:tenant)
  end
end
