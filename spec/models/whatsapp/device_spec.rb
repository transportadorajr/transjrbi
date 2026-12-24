require 'rails_helper'

RSpec.describe Whatsapp::Device do
  let!(:device) { create(:whatsapp_device) }

  it 'is removed with its user, so the foreign key never blocks it' do
    expect { device.user.destroy! }.to change(described_class, :count).by(-1)
  end

  context 'with messages of the removed gateway' do
    let!(:message) { create(:whatsapp_message, tenant: device.tenant) }
    let!(:other_message) { create(:whatsapp_message, tenant: device.tenant) }

    before { Whatsapp::Message.where(id: message.id).update_all("device_id = #{device.id}") }

    it 'removes only its messages when the user is removed' do
      expect { device.user.destroy! }.to change(described_class, :count).by(-1)
      expect(Whatsapp::Message.all).to contain_exactly(other_message)
    end
  end
end
