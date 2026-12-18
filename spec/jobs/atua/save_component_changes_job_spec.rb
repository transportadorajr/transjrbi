require 'rails_helper'

RSpec.describe Atua::SaveComponentChangesJob do
  let!(:tenant) { create(:tenant) }

  it 'saves the component changes of the expenses of the tenant' do
    allow(Atua::SaveComponentChangesCommand).to receive(:call)

    described_class.perform_now(tenant.id)

    expect(Atua::SaveComponentChangesCommand).to have_received(:call).with(tenant)
  end
end
