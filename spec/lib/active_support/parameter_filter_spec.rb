require 'rails_helper'

RSpec.describe ActiveSupport::ParameterFilter do
  let(:filter) { described_class.new(Rails.application.config.filter_parameters) }

  it 'keeps the token of the Evolution webhook, the phones and the text out of the log' do
    payload = {
      'event' => 'messages.upsert', 'apikey' => 'secret', 'sender' => '5511777777777',
      'data' => {
        'key' => { 'remoteJid' => '5511999999999', 'remoteJidAlt' => '5511888888888' }, 'pushName' => 'Maria',
        'message' => { 'conversation' => 'Oi' }, 'contextInfo' => { 'quotedMessage' => 'Oi' }, 'messageType' => 'conversation'
      }
    }

    filtered = filter.filter(payload)

    expect(filtered.to_json).not_to match(/secret|5511|Maria|Oi/)
    expect(filtered).to include('event' => 'messages.upsert')
    expect(filtered['data']).to include('messageType' => 'conversation')
  end
end
