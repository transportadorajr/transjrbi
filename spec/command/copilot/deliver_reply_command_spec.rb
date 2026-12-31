require 'rails_helper'

RSpec.describe Copilot::DeliverReplyCommand do
  let!(:instance) { create(:evolution_instance) }
  let!(:whatsapp_message) { create(:whatsapp_message, tenant: instance.tenant, provider_type: :evolution) }
  let(:presence_url) { 'https://whatsapp.example.test/chat/sendPresence/copiloto-jr' }
  let(:send_url) { 'https://whatsapp.example.test/message/sendText/copiloto-jr' }
  let(:parts) { ['a' * 400, 'b' * 400, 'c' * 400] }
  let(:calls) { [] }

  before do
    stub_request(:post, presence_url).to_return do |request|
      calls << [:typing, JSON.parse(request.body)['delay']]
      { status: 201, body: { presence: 'composing' }.to_json }
    end
    stub_request(:post, send_url).to_return { |request| send_response(JSON.parse(request.body)['text']) }
  end

  def send_response(text)
    calls << [:text, text]
    { status: 201, body: { key: { id: SecureRandom.hex } }.to_json }
  end

  def deliver(text = parts.join("\n\n"))
    described_class.call(whatsapp_message, text, delivery_id: 'job-1')
  end

  it 'types for one to three seconds before each part and sends them in order' do
    deliver

    expect(calls.map(&:first)).to eq(%i[typing text] * 3)
    expect(calls.each_slice(2).map { |_, sent| sent.last }).to eq(parts)
    expect(calls.each_slice(2).map { |typing, _| typing.last }).to all(be_between(1000, 3000))
  end

  it 'links the other parts to the first one' do
    deliver

    expect(Whatsapp::Message.sent.order(:id).pluck(:delivery_id, :first_delivery_id, :body, :status_type)).to eq(
      [['job-1', nil, parts[0], 'sent'], ['job-1:2', 'job-1', parts[1], 'sent'], ['job-1:3', 'job-1', parts[2], 'sent']],
    )
  end

  it 'continues from the part that failed, without repeating the others' do
    stub_request(:post, send_url)
      .with(body: hash_including(text: parts[1]))
      .to_return({ status: 503 }, { status: 201, body: { key: { id: 'BAE5' } }.to_json })

    expect { deliver }.to raise_error(Whatsapp::UnavailableError)
    expect(Whatsapp::Message.sent.order(:id).pluck(:status_type)).to eq(%w[sent failed])

    deliver

    expect(Whatsapp::Message.sent.order(:id).pluck(:status_type)).to eq(%w[sent sent sent])
    expect(calls.count([:text, parts[0]])).to eq(1)
  end

  context 'with a message received by another number of the tenant' do
    let!(:other_instance) do
      create(:evolution_instance, tenant: instance.tenant, name: 'Motoristas', instance_name: 'motoristas', default_at: nil, instance_token: 'drivers-token')
    end
    let(:other_send_url) { 'https://whatsapp.example.test/message/sendText/motoristas' }

    before do
      whatsapp_message.update!(evolution_instance: other_instance)
      stub_request(:post, 'https://whatsapp.example.test/chat/sendPresence/motoristas').to_return(status: 201, body: '{}')
      stub_request(:post, other_send_url).to_return(status: 201, body: { key: { id: 'BAE5' } }.to_json)
    end

    it 'answers through the number the contact wrote to' do
      deliver('Oi!')

      expect(WebMock).to have_requested(:post, other_send_url).with(headers: { 'apikey' => 'drivers-token' }).once
      expect(Whatsapp::Message.sent.sole).to have_attributes(evolution_instance: other_instance, status_type: 'sent')
      expect(calls).to be_empty
    end
  end

  it 'sends the reply even when the typing fails' do
    stub_request(:post, presence_url).to_return(status: 400)

    deliver('Oi!')

    expect(Whatsapp::Message.sent.sole).to have_attributes(body: 'Oi!', status_type: 'sent', phone: whatsapp_message.phone, provider_type: 'evolution')
  end
end
