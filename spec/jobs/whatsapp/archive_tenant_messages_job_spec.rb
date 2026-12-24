require 'rails_helper'

RSpec.describe Whatsapp::ArchiveTenantMessagesJob do
  let!(:message) { create(:whatsapp_message, sent_at: 181.days.ago) }

  before { allow(Rails.error).to receive(:report) }

  it 'archives the messages of the tenant' do
    expect { described_class.perform_now(message.tenant_id) }.to change(Whatsapp::Message, :count).by(-1)
  end

  it 'does nothing for a tenant that was removed' do
    expect { described_class.perform_now(0) }.not_to change(Whatsapp::Message, :count)
  end

  it 'tries again when the storage fails, reporting only the last attempt' do
    allow(Whatsapp::ArchiveExpiredMessagesCommand).to receive(:call).and_raise(R2::RequestError)

    expect { perform_enqueued_jobs { described_class.perform_later(message.tenant_id) } }.to raise_error(Minitest::UnexpectedError, /R2::RequestError/)
    expect(Whatsapp::ArchiveExpiredMessagesCommand).to have_received(:call).exactly(5).times
    expect(Rails.error).to have_received(:report).with(an_instance_of(R2::RequestError), severity: :error).once
  end

  it 'reports a tenant without the storage configured at once, keeping its messages' do
    allow(R2::Client).to receive(:for).and_raise(R2::ConfigurationError)

    expect { described_class.perform_now(message.tenant_id) }.to raise_error(R2::ConfigurationError).and not_change(Whatsapp::Message, :count)
    expect(Rails.error).to have_received(:report).with(an_instance_of(R2::ConfigurationError), severity: :error).once
  end
end
