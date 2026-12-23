require 'rails_helper'

RSpec.describe Copilot::LimitContactCommand do
  let(:now) { Time.zone.local(2026, 12, 23, 15) }
  let!(:tenant) { create(:tenant) }
  let!(:contact) { create(:copilot_contact, tenant:) }
  let!(:conversation) { create(:copilot_conversation, tenant:, contact:) }
  let!(:whatsapp_message) { create(:whatsapp_message, tenant:, provider_type: :evolution, created_at: now) }

  before do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
    travel_to(now)
  end

  def accept(count, created_at, conversation: self.conversation)
    Array.new(count) { create(:copilot_message, conversation:, whatsapp_message: create(:whatsapp_message, tenant: conversation.tenant, created_at:)) }
  end

  def limit(message = whatsapp_message)
    described_class.call(contact, message)
  end

  context 'with nine messages in the last minute' do
    before { accept(9, now - 30.seconds) }

    it 'accepts one more' do
      expect(limit).to be_nil
      expect(Copilot::SendReplyJob).not_to have_been_enqueued
    end
  end

  context 'with ten messages in the last minute' do
    let!(:accepted) { accept(10, now - 30.seconds) }

    it 'refuses the next ones and warns the contact once' do
      expect(Array.new(3) { limit }).to eq(%i[minute minute minute])
      expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.minute_limit')).once
    end

    it 'does not limit another attempt of an accepted message' do
      expect(limit(accepted.last.whatsapp_message)).to be_nil
    end

    context 'when the message waited in the queue' do
      before { travel_to(now + 5.minutes) }

      it 'counts by the time the messages arrived' do
        expect(limit).to eq(:minute)
      end
    end

    context 'with the limit reached again two minutes later' do
      let!(:next_message) { create(:whatsapp_message, tenant:, provider_type: :evolution, created_at: now + 2.minutes) }

      before { accept(10, now + 2.minutes) }

      it 'warns the contact again' do
        limit
        travel_to(now + 2.minutes)
        limit(next_message)

        expect(Copilot::SendReplyJob).to have_been_enqueued.twice
      end
    end
  end

  context 'with ten messages more than a minute ago' do
    before { accept(10, now - 61.seconds) }

    it 'accepts again' do
      expect(limit).to be_nil
    end
  end

  context 'with ninety-nine messages in the day' do
    before { accept(99, now - 2.hours) }

    it 'accepts one more' do
      expect(limit).to be_nil
    end
  end

  context 'with a hundred messages in the day' do
    let!(:tomorrow_message) { create(:whatsapp_message, tenant:, provider_type: :evolution, created_at: now.tomorrow.beginning_of_day) }

    before { accept(100, now - 2.hours) }

    it 'refuses the next ones until midnight and warns the contact once' do
      expect(Array.new(2) { limit }).to eq(%i[day day])
      expect(Copilot::SendReplyJob).to have_been_enqueued.with(whatsapp_message.id, I18n.t('copilot.replies.day_limit')).once
      expect(limit(tomorrow_message)).to be_nil
    end
  end

  context 'with another contact that reached the limit' do
    let!(:other_conversation) { create(:copilot_conversation) }

    before { accept(10, now, conversation: other_conversation) }

    it 'does not limit this one' do
      expect(limit).to be_nil
    end
  end
end
