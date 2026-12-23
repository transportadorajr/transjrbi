require 'rails_helper'

RSpec.describe Copilot::LimitContactCommand do
  let!(:tenant) { create(:tenant) }
  let!(:contact) { create(:copilot_contact, tenant:) }
  let!(:conversation) { create(:copilot_conversation, tenant:, contact:) }
  let(:now) { Time.zone.local(2026, 12, 23, 15) }

  before do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    travel_to(now)
  end

  def receive_message(created_at = Time.current)
    create(:whatsapp_message, tenant:, provider_type: :evolution, created_at:)
  end

  def accept(count, created_at, conversation: self.conversation)
    Array.new(count) { create(:copilot_message, conversation:, whatsapp_message: create(:whatsapp_message, tenant: conversation.tenant, created_at:)) }
  end

  def limit(message = receive_message)
    described_class.call(contact, message)
  end

  it 'accepts up to ten messages in a minute' do
    accept(9, 30.seconds.ago)
    expect(limit).to be_nil

    accept(1, 30.seconds.ago)
    expect(limit).to eq(:minute)
    expect(Copilot::SendReplyJob).to have_been_enqueued.with(anything, I18n.t('copilot.replies.minute_limit')).once
  end

  it 'accepts again after a minute' do
    accept(10, 61.seconds.ago)

    expect(limit).to be_nil
  end

  it 'counts by the time the messages arrived, even when they waited in the queue' do
    accept(10, 5.minutes.ago)

    expect(limit(receive_message(5.minutes.ago))).to eq(:minute)
  end

  it 'accepts up to a hundred messages a day, until midnight' do
    accept(99, 2.hours.ago)
    expect(limit).to be_nil

    accept(1, 2.hours.ago)
    expect(limit).to eq(:day)
    expect(Copilot::SendReplyJob).to have_been_enqueued.with(anything, I18n.t('copilot.replies.day_limit')).once

    travel_to(now.tomorrow.beginning_of_day)
    expect(limit).to be_nil
  end

  it 'warns the contact once per period' do
    accept(10, now)
    3.times { limit }
    expect(Copilot::SendReplyJob).to have_been_enqueued.once

    travel_to(now + 2.minutes)
    accept(10, Time.current)
    limit
    expect(Copilot::SendReplyJob).to have_been_enqueued.twice
  end

  it 'does not limit another attempt of an accepted message' do
    message = accept(11, now).last

    expect(limit(message.whatsapp_message)).to be_nil
  end

  context 'with another contact that reached the limit' do
    let!(:other_conversation) { create(:copilot_conversation) }

    it 'does not limit this one' do
      accept(10, now, conversation: other_conversation)

      expect(limit).to be_nil
    end
  end
end
