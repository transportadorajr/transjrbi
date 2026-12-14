require 'rails_helper'

RSpec.describe Whatsapp::ReceiveMessageJob do
  it 'stores the received message' do
    allow(Whatsapp::ReceiveMessageCommand).to receive(:call)

    described_class.perform_now({ 'id' => '1' })

    expect(Whatsapp::ReceiveMessageCommand).to have_received(:call).with({ 'id' => '1' })
  end
end
