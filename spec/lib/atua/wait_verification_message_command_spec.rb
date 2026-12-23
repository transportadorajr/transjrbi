require 'rails_helper'

RSpec.describe Atua::WaitVerificationMessageCommand do
  let(:tenant) { build_stubbed(:tenant) }
  let(:client) { instance_double(Atua::MailboxClient) }
  let(:command) { described_class.new(tenant, since: Time.current, client:) }
  let(:message) { Atua::MailboxMessage.new(sender: 'codigo@atua.test', subject: 'Verificação', text: 'Texto', received_at: Time.current) }

  before { allow(command).to receive(:sleep) }

  it 'waits until the message arrives' do
    allow(client).to receive(:latest_message).and_return(nil, nil, message)

    expect(command.call).to eq(message)
    expect(command).to have_received(:sleep).with(10).twice
  end

  it 'gives up after the last attempt' do
    allow(client).to receive(:latest_message).and_return(nil)

    expect(command.call).to be_nil
    expect(client).to have_received(:latest_message).exactly(12).times
  end

  it 'does not insist when the mailbox refuses the access' do
    allow(client).to receive(:latest_message).and_raise(Atua::MailboxAuthenticationError)

    expect { command.call }.to raise_error(Atua::MailboxAuthenticationError)
    expect(client).to have_received(:latest_message).once
  end
end
