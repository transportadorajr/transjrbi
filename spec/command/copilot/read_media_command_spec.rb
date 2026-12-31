require 'rails_helper'

RSpec.describe Copilot::ReadMediaCommand do
  let!(:tenant) { create(:tenant) }
  let!(:default_instance) { create(:evolution_instance, tenant:) }
  let!(:instance) { create(:evolution_instance, tenant:, instance_name: 'motoristas', default_at: nil) }
  let!(:conversation) { create(:copilot_conversation, contact: create(:copilot_contact, tenant:)) }
  let!(:text) { create(:copilot_message, conversation:, whatsapp_message: create(:whatsapp_message, tenant:, provider_type: :evolution)) }
  let!(:audio) do
    create(:copilot_message, conversation:, whatsapp_message: create(:whatsapp_message, tenant:, evolution_instance: instance, content_type: 'audioMessage'))
  end
  let!(:image) do
    create(:copilot_message, conversation:, whatsapp_message: create(:whatsapp_message, tenant:, evolution_instance: instance, content_type: 'imageMessage'))
  end
  let(:adapter) { instance_double(Whatsapp::Adapter) }

  before do
    create(:open_ai_account, tenant:)
    allow(Whatsapp::Adapter).to receive(:for).with(instance).and_return(adapter)
    allow(Rails.error).to receive(:report)
  end

  def stub_media(content, content_type)
    allow(adapter).to receive(:media).and_return(Whatsapp::Media.new(content_type:, base64: [content].pack('m0')))
  end

  it 'reads nothing from a text' do
    expect(described_class.call(text)).to have_attributes(image_url: nil, failure: nil)
  end

  it 'transcribes an audio once' do
    stub_media('audio', 'audio/ogg; codecs=opus')
    request = stub_transcription(' Cadê minha carga? ')

    2.times { expect(described_class.call(audio).failure).to be_nil }

    expect(audio.reload.transcription).to eq('Cadê minha carga?')
    expect(request).to have_been_requested.once
  end

  it 'returns the photo as a data URL' do
    stub_media('photo', 'image/jpeg')

    expect(described_class.call(image).image_url).to eq("data:image/jpeg;base64,#{['photo'].pack('m0')}")
  end

  it 'refuses a file bigger than the limit' do
    stub_media('a' * (described_class::MAX_SIZE + 1.kilobyte), 'image/jpeg')

    expect(described_class.call(image).failure).to eq(:too_large)
  end

  it 'refuses formats the AI does not read and empty files' do
    [[audio, 'a', 'audio/amr', :unreadable_audio], [image, 'a', 'image/heic', :unreadable_image],
     [audio, '', 'audio/ogg', :unreadable_audio], [image, '', 'image/jpeg', :unreadable_image]].each do |message, content, mime, failure|
      stub_media(content, mime)

      expect(described_class.call(message).failure).to eq(failure)
    end
  end

  it 'tells when nothing was said in the audio' do
    stub_media('audio', 'audio/ogg')
    stub_transcription(' ')

    expect(described_class.call(audio).failure).to eq(:unreadable_audio)
  end

  it 'reports a refused audio and keeps the error' do
    stub_media('audio', 'audio/ogg')
    stub_request(:post, OpenAiResponses::TRANSCRIPTIONS_URL).to_return(open_ai_error(400, message: 'Invalid file'))

    expect(described_class.call(audio).failure).to eq(:unreadable_audio)
    expect(audio.reload.error_message).to include('Invalid file')
    expect(Rails.error).to have_received(:report).with(an_instance_of(OpenAi::RequestError), severity: :error).once
  end

  it 'raises the errors that another attempt or the team can fix' do
    [Whatsapp::UnavailableError, Whatsapp::UnknownDeliveryError, Whatsapp::AuthenticationError].each do |error|
      allow(adapter).to receive(:media).and_raise(error)

      expect { described_class.call(image) }.to raise_error(error)
    end
  end
end
