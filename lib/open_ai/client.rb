require 'openai'

module OpenAi
  class Client
    BASE_URL = 'https://api.openai.com/v1'.freeze
    TIMEOUT = 60
    MAX_RETRIES = 2
    MAX_OUTPUT_TOKENS = 4_096
    TRANSCRIPTION_MODEL = 'gpt-transcribe'.freeze
    TRANSCRIPTION_FORMAT = 'json'.freeze
    TRANSCRIPTION_LANGUAGES = %w[pt].freeze
    ENCRYPTED_REASONING = 'reasoning.encrypted_content'.freeze
    QUOTA_EXCEEDED = 'insufficient_quota'.freeze

    class << self
      def for(tenant)
        new(api_key: OpenAi.api_key(tenant), model: tenant.open_ai_account.default_model)
      end
    end

    def initialize(api_key:, model:)
      @api_key = api_key
      @model = model
    end

    def respond(instructions:, input:, tools: [])
      response = Response.cast(JSON.parse(create_response(instructions:, input:, tools:).to_json))
      raise RequestError, I18n.t('open_ai.errors.failed', message: response.error_message || '-') if response.failed?

      response
    end

    def transcribe(audio:, filename:, content_type:, keywords: [])
      Transcription.cast(JSON.parse(create_transcription(audio:, filename:, content_type:, keywords:).to_json))
    end

    def inspect
      "#<#{self.class.name} model=#{model} api_key=[FILTERED]>"
    end

    private

    attr_reader :api_key, :model

    def create_response(instructions:, input:, tools:)
      with_errors { openai.responses.create(Entity.serialize(build_request(instructions:, input:, tools:)).symbolize_keys) }
    end

    def create_transcription(audio:, filename:, content_type:, keywords:)
      request = TranscriptionRequest.new(
        file: OpenAI::FilePart.new(audio, filename:, content_type:), model: TRANSCRIPTION_MODEL, languages: TRANSCRIPTION_LANGUAGES, keywords:,
        response_format: TRANSCRIPTION_FORMAT
      )

      with_errors { openai.audio.transcriptions.create(Entity.serialize(request).symbolize_keys) }
    end

    def with_errors
      yield
    rescue OpenAI::Errors::AuthenticationError, OpenAI::Errors::PermissionDeniedError => e
      raise AuthenticationError.new(I18n.t('open_ai.errors.unauthorized', status: e.status), status: e.status)
    rescue OpenAI::Errors::RateLimitError => e
      raise rate_limit_error(e)
    rescue OpenAI::Errors::APIConnectionError => e
      raise UnavailableError, I18n.t('open_ai.errors.request_failed', reason: e.message)
    rescue OpenAI::Errors::InternalServerError => e
      raise UnavailableError.new(I18n.t('open_ai.errors.unavailable', status: e.status), status: e.status)
    rescue OpenAI::Errors::APIError => e
      raise RequestError.new(I18n.t('open_ai.errors.rejected', status: e.status, message: api_message(e)), status: e.status)
    end

    def api_message(error)
      body = error.body
      details = body.is_a?(Hash) ? body.with_indifferent_access[:error] : nil

      (details.is_a?(Hash) ? details[:message] : details).presence || '-'
    end

    def rate_limit_error(error)
      return QuotaExceededError.new(I18n.t('open_ai.errors.quota_exceeded'), status: error.status) if error.code == QUOTA_EXCEEDED

      RateLimitError.new(I18n.t('open_ai.errors.rate_limited'), status: error.status)
    end

    def build_request(instructions:, input:, tools:)
      ResponseRequest.new(
        model:, instructions:, input:, tools:, max_output_tokens: MAX_OUTPUT_TOKENS, store: false, include: [ENCRYPTED_REASONING],
      )
    end

    def openai
      @openai ||= OpenAI::Client.new(
        api_key:, base_url: BASE_URL, organization: nil, project: nil, timeout: TIMEOUT, max_retries: MAX_RETRIES,
        http_client: HttpTransport.new(secrets: [api_key])
      )
    end
  end
end
