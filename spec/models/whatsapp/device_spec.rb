require 'rails_helper'

RSpec.describe Whatsapp::Device do
  let!(:device) { create(:whatsapp_device) }

  it 'is removed with its user, so the foreign key never blocks it' do
    expect { device.user.destroy! }.to change(described_class, :count).by(-1)
  end
end
