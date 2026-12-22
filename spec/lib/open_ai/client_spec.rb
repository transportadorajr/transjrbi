require 'rails_helper'

RSpec.describe OpenAi::Client do
  let(:client) { described_class.new(api_key: 'open-ai-key', model: 'gpt-6-luna') }
  let(:url) { 'https://api.openai.com/v1/responses' }
  let(:question) { OpenAi::Message.new(role: :user, content: 'Onde está minha carga?') }
  let(:tool) do
    OpenAi::Tool.build(
      name: 'ordens_e_infos', description: 'Consulta as ordens.',
      parameters: { type: 'object', properties: { plate: { type: %w[string null] } }, required: %w[plate], additionalProperties: false }
    )
  end
  let(:text_output) do
    [{ id: 'msg_1', type: 'message', role: 'assistant', status: 'completed', content: [{ type: 'output_text', text: 'Em viagem.', annotations: [] }] }]
  end
  let(:tool_output) do
    [
      { id: 'rs_1', type: 'reasoning', summary: [], encrypted_content: 'encrypted-reasoning' },
      { id: 'fc_1', type: 'function_call', status: 'completed', call_id: 'call_1', name: 'ordens_e_infos', arguments: '{"plate":"ABC1D23"}' },
      { id: 'fc_2', type: 'function_call', status: 'completed', call_id: 'call_2', name: 'agenda_manutencao', arguments: '{}' },
    ]
  end

  def payload(output, **attributes)
    {
      id: 'resp_1', object: 'response', created_at: 1_798_000_000, status: 'completed', model: 'gpt-6-luna', output:, error: nil, incomplete_details: nil,
      usage: {
        input_tokens: 120, input_tokens_details: { cached_tokens: 20, cache_write_tokens: 0 },
        output_tokens: 30, output_tokens_details: { reasoning_tokens: 10 }, total_tokens: 150
      }, **attributes
    }
  end

  def json_response(body, status: 200, **headers)
    { status:, body: body.to_json, headers: { 'Content-Type' => 'application/json', **headers } }
  end

  def error_response(status, code: nil, message: 'Something went wrong')
    json_response({ error: { message:, type: 'error', param: nil, code: } }, status:, 'retry-after-ms' => '1')
  end

  def respond(input: [question], tools: [tool])
    client.respond(instructions: 'Responda em português.', input:, tools:)
  end

  describe '.for' do
    context 'with a configured account' do
      let!(:account) { create(:open_ai_account, api_key: 'tenant-key', default_model: 'gpt-6.1-terra') }

      it 'uses the key and the model of the account' do
        stub_request(:post, url).to_return(json_response(payload(text_output)))

        described_class.for(account.tenant).respond(instructions: 'Responda.', input: [question])

        expect(WebMock).to have_requested(:post, url)
          .with(headers: { 'Authorization' => 'Bearer tenant-key' }, body: hash_including(model: 'gpt-6.1-terra')).once
      end
    end

    context 'without an account' do
      let!(:tenant) { create(:tenant) }

      it 'raises a configuration error' do
        expect { described_class.for(tenant) }.to raise_error(OpenAi::ConfigurationError, /falta a chave da API/)
      end
    end
  end

  describe '#respond' do
    it 'sends the conversation without storing it at the provider' do
      stub_request(:post, url).to_return(json_response(payload(text_output)))

      respond

      expect(WebMock).to have_requested(:post, url).with(
        body: {
          model: 'gpt-6-luna', instructions: 'Responda em português.', input: [{ role: 'user', content: 'Onde está minha carga?' }],
          tools: [
            {
              type: 'function', name: 'ordens_e_infos', description: 'Consulta as ordens.', strict: true,
              parameters: { type: 'object', properties: { plate: { type: %w[string null] } }, required: %w[plate], additionalProperties: false }
            },
          ],
          max_output_tokens: 4096, store: false, include: ['reasoning.encrypted_content']
        },
      ).once
    end

    it 'returns the text and the tokens' do
      stub_request(:post, url).to_return(json_response(payload(text_output)))

      response = respond

      expect(response).to have_attributes(id: 'resp_1', model: 'gpt-6-luna', completed?: true, text: 'Em viagem.', tool_calls: [])
      expect(response.usage).to have_attributes(input_tokens: 120, cached_tokens: 20, output_tokens: 30, reasoning_tokens: 10, total_tokens: 150)
    end

    it 'returns every tool call' do
      stub_request(:post, url).to_return(json_response(payload(tool_output)))

      response = respond

      expect(response.text).to be_nil
      expect(response.tool_calls.map { |call| [call.call_id, call.name, call.arguments] })
        .to eq([['call_1', 'ordens_e_infos', { 'plate' => 'ABC1D23' }], ['call_2', 'agenda_manutencao', {}]])
    end

    it 'continues the conversation with the previous output and the results of the tools' do
      stub_request(:post, url).to_return(json_response(payload(tool_output)), json_response(payload(text_output)))

      first = respond
      results = first.tool_calls.map { |call| OpenAi::ToolResult.for(call, { status: :not_found }) }
      second = respond(input: [question, *first.output, *results])

      expect(second.text).to eq('Em viagem.')
      expect(WebMock).to(have_requested(:post, url).with do |request|
        JSON.parse(request.body)['input'] == [
          { 'role' => 'user', 'content' => 'Onde está minha carga?' }, *tool_output.map(&:deep_stringify_keys),
          { 'type' => 'function_call_output', 'call_id' => 'call_1', 'output' => '{"status":"not_found"}' },
          { 'type' => 'function_call_output', 'call_id' => 'call_2', 'output' => '{"status":"not_found"}' }
        ]
      end.once)
    end

    it 'tells when the answer was cut' do
      stub_request(:post, url).to_return(json_response(payload(text_output, status: 'incomplete', incomplete_details: { reason: 'max_output_tokens' })))

      expect(respond).to have_attributes(incomplete?: true, incomplete_reason: 'max_output_tokens', text: 'Em viagem.')
    end

    it 'raises a request error when the model fails to answer' do
      stub_request(:post, url).to_return(json_response(payload([], status: 'failed', error: { code: 'server_error', message: 'Model crashed' })))

      expect { respond }.to raise_error(OpenAi::RequestError, 'A OpenAI não conseguiu gerar a resposta: Model crashed')
    end

    it 'ignores the environment variables read by the gem' do
      ClimateControl.modify(OPENAI_API_KEY: 'env-key', OPENAI_BASE_URL: 'https://other.example.test', OPENAI_ORG_ID: 'env-org', OPENAI_PROJECT_ID: 'env-project') do
        stub_request(:post, url).to_return(json_response(payload(text_output)))
        respond
      end

      expect(WebMock).to(have_requested(:post, url).with do |request|
        request.headers['Authorization'] == 'Bearer open-ai-key' && request.headers.keys.grep(/organization|project/i).empty?
      end.once)
    end

    it 'records the request with the key filtered' do
      stub_request(:post, url).to_return(json_response(payload(text_output)))

      expect { respond }.to change(Admin::HttpRequest.open_ai, :count).by(1)

      request = Admin::HttpRequest.last
      expect(request).to have_attributes(http_method: 'POST', url:, status_code: 200)
      expect(request.request_headers['authorization']).to eq('Bearer [FILTERED]')
      expect(request.request_body).to include('Onde está minha carga?')
      expect(request.response_body).to include('Em viagem.')
      expect(request.attributes.to_json).not_to include('open-ai-key')
    end

    it 'records every attempt of a request that is retried' do
      stub_request(:post, url).to_return(error_response(503), json_response(payload(text_output)))

      expect { expect(respond.text).to eq('Em viagem.') }.to change(Admin::HttpRequest.open_ai, :count).by(2)
      expect(Admin::HttpRequest.order(:id).pluck(:status_code)).to eq([503, 200])
    end

    it 'raises an authentication error without repeating the message of the API' do
      stub_request(:post, url).to_return(error_response(401, message: 'Incorrect API key provided: open-ai-key'))

      expect { respond }.to raise_error(OpenAi::AuthenticationError) { |error|
        expect(error).to have_attributes(status: 401, message: 'A OpenAI recusou a chave da API (HTTP 401).')
      }
    end

    it 'raises a rate limit error after the retries' do
      stub_request(:post, url).to_return(error_response(429, code: 'rate_limit_exceeded'))

      expect { respond }.to raise_error(OpenAi::RateLimitError) { |error| expect(error.status).to eq(429) }
      expect(WebMock).to have_requested(:post, url).times(3)
    end

    it 'raises a quota error when the account has no balance' do
      stub_request(:post, url).to_return(error_response(429, code: 'insufficient_quota'))

      expect { respond }.to raise_error(OpenAi::QuotaExceededError, 'O saldo ou o limite de gasto da conta da OpenAI acabou.')
    end

    it 'raises an unavailable error when the API keeps failing' do
      stub_request(:post, url).to_return(error_response(500))

      expect { respond }.to raise_error(OpenAi::UnavailableError, 'A OpenAI está indisponível (HTTP 500).')
    end

    it 'raises a request error with the message of the API when the request is refused' do
      stub_request(:post, url).to_return(error_response(400, message: 'Invalid schema'))

      expect { respond }.to raise_error(OpenAi::RequestError, 'A OpenAI recusou a requisição (HTTP 400): Invalid schema')
    end

    it 'does not repeat a request that may have been processed after a read timeout' do
      stub_request(:post, url).to_raise(Net::ReadTimeout)

      expect { respond }.to raise_error(OpenAi::UnavailableError, /\AA requisição para a OpenAI falhou/)
      expect(WebMock).to have_requested(:post, url).once
      expect(Admin::HttpRequest.last).to have_attributes(integration_type: 'open_ai', status_code: nil, error_class: 'Net::ReadTimeout')
    end

    it 'retries a refused connection' do
      stub_request(:post, url).to_raise(Errno::ECONNREFUSED).then.to_return(json_response(payload(text_output)))

      expect(respond.text).to eq('Em viagem.')
    end
  end

  it 'sends a photo without recording it, even when it is bigger than the recorded body' do
    data_url = "data:image/jpeg;base64,#{['a' * 2.megabytes].pack('m0')}"
    stub_request(:post, url).to_return(json_response(payload(text_output)))

    respond(input: [OpenAi::ImageMessage.build(text: 'Que carga é essa?', image_url: data_url)])

    expect(WebMock).to(have_requested(:post, url).with do |request|
      JSON.parse(request.body)['input'].sole['content'].last == { 'type' => 'input_image', 'image_url' => data_url, 'detail' => 'high' }
    end.once)
    expect(Admin::HttpRequest.last.request_body).to include('Que carga é essa?', '[FILTERED]').and not_include('base64')
  end

  describe '#transcribe' do
    let(:transcriptions_url) { 'https://api.openai.com/v1/audio/transcriptions' }
    let(:audio) { "OggS\x00\xFFaudio".b }

    def transcribe
      client.transcribe(audio:, filename: 'audio.ogg', content_type: 'audio/ogg', keywords: %w[CT-e])
    end

    it 'sends the whole audio again on each attempt and returns the text' do
      stub_request(:post, transcriptions_url).to_return(error_response(503), json_response({ text: 'Cadê minha carga?' }))

      expect(transcribe.text).to eq('Cadê minha carga?')
      expect(WebMock).to(have_requested(:post, transcriptions_url).with do |request|
        body = request.body.b
        [audio, 'gpt-transcribe', 'filename="audio.ogg"', 'audio/ogg', 'CT-e', 'pt'].all? { |part| body.include?(part.b) }
      end.twice)
    end

    it 'never records the audio' do
      stub_request(:post, transcriptions_url).to_return(json_response({ text: 'Oi' }))
      transcribe

      expect(Admin::HttpRequest.last).to have_attributes(request_body: nil, status_code: 200, response_body: include('Oi'))
    end

    it 'raises a request error when the audio is refused' do
      stub_request(:post, transcriptions_url).to_return(error_response(400, message: 'Invalid file format'))

      expect { transcribe }.to raise_error(an_instance_of(OpenAi::RequestError), /Invalid file format/)
    end
  end

  describe '#inspect' do
    it 'never shows the key' do
      expect(client.inspect).to eq('#<OpenAi::Client model=gpt-6-luna api_key=[FILTERED]>')
    end
  end
end
