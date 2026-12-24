require 'rails_helper'

RSpec.describe Whatsapp::ArchiveExpiredMessagesJob do
  let!(:expired) { create(:whatsapp_message, sent_at: 181.days.ago) }
  let!(:recent) { create(:whatsapp_message) }

  it 'enqueues one job for each tenant with expired messages' do
    described_class.perform_now

    expect(Whatsapp::ArchiveTenantMessagesJob).to have_been_enqueued.with(expired.tenant_id).once
    expect(Whatsapp::ArchiveTenantMessagesJob).not_to have_been_enqueued.with(recent.tenant_id)
  end

  it 'is scheduled for the 1st of each month at 3h15' do
    expect(GoodJob.configuration.cron.fetch(:whatsapp_expired_messages).slice(:cron, :class))
      .to eq(cron: '15 3 1 * * America/Sao_Paulo', class: 'Whatsapp::ArchiveExpiredMessagesJob')
  end
end
