require 'rails_helper'

RSpec.describe Whatsapp::Message do
  it 'accepts a message without phone, sender name and body' do
    expect(build(:whatsapp_message, phone: nil, sender_name: nil, body: nil)).to be_valid
  end

  it 'requires the identification, the type and the sending time' do
    message = described_class.new

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:external_id, :sender, :content_type, :sent_at)
  end

  it 'requires the recipient and the text of a sent message' do
    message = described_class.new(direction_type: :sent)

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:phone, :body, :content_type, :sent_at)
  end
end
