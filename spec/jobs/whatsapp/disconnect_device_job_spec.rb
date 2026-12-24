require 'rails_helper'

RSpec.describe Whatsapp::DisconnectDeviceJob do
  let!(:device) { create(:whatsapp_device) }

  it 'performs a job enqueued by the previous version without calling any API' do
    expect { described_class.perform_now(device) }.not_to raise_error
    expect(WebMock).not_to have_requested(:any, /./)
  end
end
