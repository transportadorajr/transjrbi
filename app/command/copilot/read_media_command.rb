module Copilot
  class ReadMediaCommand
    MAX_SIZE = 10.megabytes
    IMAGE_TYPES = %w[image/jpeg image/png image/webp].freeze
    AUDIO_EXTENSIONS = {
      'audio/ogg' => 'ogg', 'audio/opus' => 'ogg', 'audio/mpeg' => 'mp3', 'audio/mp3' => 'mp3', 'audio/mp4' => 'm4a', 'audio/x-m4a' => 'm4a',
      'audio/m4a' => 'm4a', 'audio/wav' => 'wav', 'audio/x-wav' => 'wav', 'audio/webm' => 'webm', 'audio/flac' => 'flac'
    }.freeze

    Result = Data.define(:image_url, :failure) do
      def initialize(image_url: nil, failure: nil)
        super
      end
    end

    class << self
      def call(message)
        new(message).call
      end
    end

    def initialize(message)
      @message = message
      @whatsapp_message = message.whatsapp_message
      @tenant = message.tenant
    end

    def call
      return Result.new if kind == :text || message.transcription.present?
      return Result.new(failure: :too_large) if media.size > MAX_SIZE

      kind == :image ? read_image : read_audio
    rescue Whatsapp::RequestError, OpenAi::RequestError => e
      raise unless refused?(e)

      message.update!(error_message: e.message)
      Rails.error.report(e, severity: :error)
      unreadable
    end

    private

    attr_reader :message, :whatsapp_message, :tenant

    def kind
      whatsapp_message.content_kind
    end

    def media
      @media ||= Whatsapp::Adapter.for(tenant, provider: whatsapp_message.provider_type.to_sym).media(whatsapp_message.external_id)
    end

    def refused?(error)
      error.instance_of?(Whatsapp::RequestError) || error.instance_of?(OpenAi::RequestError)
    end

    def unreadable
      Result.new(failure: :"unreadable_#{kind}")
    end

    def read_image
      return unreadable if media.base64.blank? || IMAGE_TYPES.exclude?(media.mime_type)

      Result.new(image_url: media.data_url)
    end

    def read_audio
      extension = AUDIO_EXTENSIONS[media.mime_type]
      return unreadable if media.base64.blank? || extension.nil?

      message.update!(transcription: transcribe("audio.#{extension}"))
      message.transcription.present? ? Result.new : unreadable
    end

    def transcribe(filename)
      OpenAi::Client.for(tenant).transcribe(
        audio: media.content, filename:, content_type: media.mime_type, keywords: I18n.t('copilot.transcription_keywords'),
      ).text.to_s.strip.presence
    end
  end
end
