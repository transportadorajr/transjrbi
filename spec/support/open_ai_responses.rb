module OpenAiResponses
  RESPONSES_URL = 'https://api.openai.com/v1/responses'.freeze
  TRANSCRIPTIONS_URL = 'https://api.openai.com/v1/audio/transcriptions'.freeze

  def open_ai_payload(output, **attributes)
    usage = { input_tokens: 100, output_tokens: 10, total_tokens: 110 }
    payload = { id: 'resp_1', object: 'response', status: 'completed', model: 'gpt-6-luna', output:, error: nil, incomplete_details: nil, usage: }

    { status: 200, body: payload.merge(attributes).to_json, headers: { 'Content-Type' => 'application/json' } }
  end

  def open_ai_text(text, **)
    open_ai_payload([{ id: 'msg_1', type: 'message', role: 'assistant', status: 'completed', content: [{ type: 'output_text', text:, annotations: [] }] }], **)
  end

  def open_ai_tool_call(name, arguments = {})
    encoded = arguments.is_a?(String) ? arguments : arguments.to_json

    open_ai_payload([{ id: 'fc_1', type: 'function_call', status: 'completed', call_id: 'call_1', name:, arguments: encoded }])
  end

  def stub_open_ai(*responses)
    stub_request(:post, RESPONSES_URL).to_return(*responses)
  end

  def stub_transcription(text)
    stub_request(:post, TRANSCRIPTIONS_URL).to_return(status: 200, body: { text: }.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  def open_ai_error(status, message: 'Something went wrong')
    { status:, body: { error: { message:, type: 'error', code: nil } }.to_json, headers: { 'Content-Type' => 'application/json', 'retry-after-ms' => '1' } }
  end

  def open_ai_requests
    WebMock::RequestRegistry.instance.requested_signatures.hash.keys
      .select { |signature| signature.uri.path == '/v1/responses' }.map { |signature| JSON.parse(signature.body) }
  end
end

RSpec.configure do |config|
  config.include OpenAiResponses
end
