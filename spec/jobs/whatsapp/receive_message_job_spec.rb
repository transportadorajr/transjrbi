require 'rails_helper'

RSpec.describe Whatsapp::ReceiveMessageJob do
  it 'stores the received message' do
    allow(Whatsapp::ReceiveMessageCommand).to receive(:call)

    described_class.perform_now({ 'id' => '1' }, client_id: 'client-1')

    expect(Whatsapp::ReceiveMessageCommand).to have_received(:call).with({ 'id' => '1' }, client_id: 'client-1')
  end

  it 'reports a message that could not be stored' do
    allow(Rails.error).to receive(:report)

    expect { described_class.perform_now({ 'id' => '1' }) }.to raise_error(ActiveRecord::RecordInvalid)
    expect(Rails.error).to have_received(:report).with(an_instance_of(ActiveRecord::RecordInvalid), severity: :error).once
  end
end
