require 'rails_helper'

RSpec.describe Copilot::RefuseContactCommand do
  let!(:message) { create(:whatsapp_message, provider_type: :evolution) }

  before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

  it 'answers the same number once a day' do
    2.times { described_class.call(message) }
    expect(Whatsapp::SendMessageJob).to have_been_enqueued.once

    travel_to(25.hours.from_now) { described_class.call(message) }
    expect(Whatsapp::SendMessageJob).to have_been_enqueued.twice
  end

  it 'answers each number and tenant on its own' do
    messages = [message, create(:whatsapp_message, tenant: message.tenant, phone: '5511988888888'), create(:whatsapp_message)]

    messages.each { |item| described_class.call(item) }

    expect(Whatsapp::SendMessageJob).to have_been_enqueued.exactly(3).times
  end
end
