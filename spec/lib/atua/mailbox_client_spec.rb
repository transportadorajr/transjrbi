require 'rails_helper'

RSpec.describe Atua::MailboxClient do
  let(:client) { described_class.new(address: 'integracao@transjr.test', password: 'app-password', sender: 'Codigo@atua.test') }
  let(:imap) { instance_double(Net::IMAP, login: nil, examine: nil, disconnect: nil) }
  let(:since) { Time.utc(2026, 12, 22, 13, 0, 0.9r) }

  before { allow(Net::IMAP).to receive(:new).and_return(imap) }

  def email(from: 'Atua <codigo@atua.test>', text: 'Mensagem de teste', content_type: 'text/plain; charset=UTF-8')
    Mail.new(from:, to: 'integracao@transjr.test', subject: 'Verificação', body: text, content_type:).to_s
  end

  def stub_messages(messages)
    allow(imap).to receive(:uid_search).and_return(messages.keys)
    allow(imap).to receive(:uid_fetch).with(messages.keys, ['INTERNALDATE']).and_return(
      messages.map { |uid, (date, _)| instance_double(Net::IMAP::FetchData, attr: { 'UID' => uid, 'INTERNALDATE' => date }) },
    )
    messages.each do |uid, (_, body)|
      allow(imap).to receive(:uid_fetch).with(uid, ['BODY.PEEK[]']).and_return([instance_double(Net::IMAP::FetchData, attr: { 'BODY[]' => body })])
    end
  end

  describe '.for' do
    let!(:tenant) { create(:tenant) }

    context 'without the access to the mailbox' do
      before { create(:atua_account, tenant:) }

      it 'raises a configuration error' do
        expect { described_class.for(tenant) }.to raise_error(Atua::ConfigurationError, /não está configurado/)
      end
    end

    context 'with the access to the mailbox' do
      before do
        create(:atua_account, tenant:, mailbox_address: 'integracao@transjr.test', mailbox_password: 'app-password', mailbox_sender: 'codigo@atua.test')
      end

      it 'builds the client of the tenant' do
        expect(described_class.for(tenant)).to be_a(described_class)
      end
    end
  end

  describe '#latest_message' do
    it 'reads the newest message of the sender without marking it as read' do
      stub_messages(1 => ['22-Dec-2026 10:00:10 -0300', email(text: 'Antiga')], 2 => ['22-Dec-2026 10:01:00 -0300', email(text: 'Nova')])

      message = client.latest_message(since:)

      expect(message).to have_attributes(subject: 'Verificação', text: 'Nova', received_at: Time.utc(2026, 12, 22, 13, 1))
      expect(message).to be_a(Entity)
      expect([message.inspect, message.to_s].join).not_to include('Nova')
      expect(imap).to have_received(:login).with('integracao@transjr.test', 'app-password')
      expect(imap).to have_received(:examine).with('INBOX')
      expect(imap).to have_received(:uid_search).with(['FROM', 'codigo@atua.test', 'SINCE', '21-Dec-2026'])
      expect(imap).to have_received(:disconnect)
    end

    it 'ignores a message received before the code was requested' do
      stub_messages(1 => ['22-Dec-2026 09:59:59 -0300', email])

      expect(client.latest_message(since:)).to be_nil
    end

    it 'accepts a message received in the same second of the request' do
      stub_messages(1 => ['22-Dec-2026 10:00:00 -0300', email])

      expect(client.latest_message(since:)).to be_present
    end

    it 'ignores another sender that contains the configured address' do
      stub_messages(1 => ['22-Dec-2026 10:01:00 -0300', email(from: 'codigo@atua.test.example.com')])

      expect(client.latest_message(since:)).to be_nil
    end

    it 'reads the text of an HTML message without its styles' do
      html = '<style>.a { color: red }</style><p>Mensagem</p> <b>HTML</b>'
      stub_messages(1 => ['22-Dec-2026 10:01:00 -0300', email(text: html, content_type: 'text/html; charset=UTF-8')])

      expect(client.latest_message(since:).text).to eq('Mensagem HTML')
    end

    it 'returns nothing when the mailbox has no message of the sender' do
      allow(imap).to receive(:uid_search).and_return([])

      expect(client.latest_message(since:)).to be_nil
    end

    it 'raises an authentication error without exposing the password' do
      response = instance_double(Net::IMAP::TaggedResponse, data: instance_double(Net::IMAP::ResponseText, text: 'Invalid app-password'))
      allow(imap).to receive(:login).and_raise(Net::IMAP::NoResponseError.new(response))

      expect { client.latest_message(since:) }.to raise_error(Atua::MailboxAuthenticationError) { |error| expect(error.message).not_to include('app-password') }
      expect(imap).to have_received(:disconnect)
    end

    it 'raises a mailbox error when Gmail is unavailable' do
      allow(Net::IMAP).to receive(:new).and_raise(Errno::ECONNREFUSED)

      expect { client.latest_message(since:) }.to raise_error(Atua::MailboxError, /ECONNREFUSED/)
    end
  end

  it 'does not show the access when inspected' do
    expect(client.inspect).to eq('#<Atua::MailboxClient>')
  end
end
