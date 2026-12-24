require 'rails_helper'

RSpec.describe Copilot::PurgeExpiredConversationsJob do
  context 'with an expired conversation' do
    before { create(:copilot_conversation, started_at: 181.days.ago) }

    it 'deletes it' do
      expect { described_class.perform_now }.to change(Copilot::Conversation, :count).by(-1)
    end
  end

  it 'is scheduled every day at 3h55' do
    expect(GoodJob.configuration.cron.fetch(:copilot_expired_conversations).slice(:cron, :class))
      .to eq(cron: '55 3 * * * America/Sao_Paulo', class: 'Copilot::PurgeExpiredConversationsJob')
  end
end
