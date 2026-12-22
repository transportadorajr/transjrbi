require 'rails_helper'

RSpec.describe Evolution::ReceivedMessage do
  def received(key: {}, message: { 'conversation' => 'Oi' })
    described_class.cast(
      'data' => { 'key' => { 'id' => '1', 'fromMe' => false, 'remoteJid' => '5511999999999@s.whatsapp.net' }.merge(key), 'message' => message },
    )
  end

  describe '#body' do
    it 'reads the text or the caption of the message' do
      expect(received.body).to eq('Oi')
      expect(received(message: { 'extendedTextMessage' => { 'text' => 'Link' } }).body).to eq('Link')
      expect(received(message: { 'imageMessage' => { 'caption' => 'Foto' } }).body).to eq('Foto')
      expect(received(message: { 'ephemeralMessage' => { 'message' => { 'extendedTextMessage' => { 'text' => 'Some' } } } }).body).to eq('Some')
    end

    it 'is nil for a media message without caption or without content' do
      expect(received(message: { 'audioMessage' => { 'seconds' => 3 } }).body).to be_nil
      expect(received(message: nil).body).to be_nil
    end
  end

  describe '#content_type' do
    it 'is the type of the content inside a temporary message' do
      message = { 'ephemeralMessage' => { 'message' => { 'messageContextInfo' => {}, 'audioMessage' => { 'seconds' => 3 } } } }
      payload = { 'messageType' => 'ephemeralMessage', 'message' => message }

      expect(described_class.cast('data' => payload).content_type).to eq('audioMessage')
      expect(described_class.cast('data' => { 'messageType' => 'imageMessage', 'message' => { 'imageMessage' => {} } }).content_type).to eq('imageMessage')
    end
  end

  describe '#phone' do
    it 'comes from the address that holds the phone' do
      expect(received.phone).to eq('5511999999999')
      expect(received(key: { 'remoteJid' => '5511999999999:12@s.whatsapp.net' }).phone).to eq('5511999999999')
      expect(received(key: { 'remoteJid' => '99@lid', 'remoteJidAlt' => '5511888888888@s.whatsapp.net' }).phone).to eq('5511888888888')
    end

    it 'is nil when WhatsApp hides the phone' do
      expect(received(key: { 'remoteJid' => '99@lid' }).phone).to be_nil
    end
  end

  describe '#private_conversation?' do
    it 'accepts only messages received from a person' do
      expect(received).to be_private_conversation
      expect(received(key: { 'remoteJid' => '99@lid' })).to be_private_conversation
      expect(received(key: { 'fromMe' => true })).not_to be_private_conversation
      expect(received(key: { 'remoteJid' => '1@g.us' })).not_to be_private_conversation
      expect(received(key: { 'remoteJid' => nil })).not_to be_private_conversation
      expect(received(key: { 'id' => nil })).not_to be_private_conversation
    end
  end
end
