require 'rails_helper'

RSpec.describe Copilot::GenerateAnswerCommand do
  let!(:tenant) { create(:tenant) }
  let!(:contact) { create(:copilot_contact, tenant:, name: 'Maria Souza') }
  let!(:message) { create(:copilot_message, conversation: create(:copilot_conversation, contact:)) }

  before { create(:open_ai_account, tenant:) }

  it 'sends the rules, who is asking and every tool' do
    stub_open_ai(open_ai_text('Oi!'))

    travel_to(Time.zone.local(2026, 12, 22, 10, 30)) { expect(described_class.call(message)).to eq('Oi!') }

    request = open_ai_requests.sole
    expect(request['instructions']).to include('Maria Souza, perfil Administrativo', '22/12/2026 10:30')
    expect(request['tools'].pluck('name')).to eq(Copilot::ExecuteToolCommand::TOOLS.keys)
    expect(message.reload).to have_attributes(input_tokens: 100, output_tokens: 10, tools_used: [])
  end

  it 'returns invalid arguments to the model instead of failing' do
    stub_open_ai(open_ai_tool_call('ordens_e_infos', 'not json'), open_ai_text('Qual é a placa?'))

    expect(described_class.call(message)).to eq('Qual é a placa?')
    expect(open_ai_requests.last['input'].last['output']).to eq('{"status":"invalid_arguments"}')
    expect(message.reload.tools_used).to eq([{ 'name' => 'ordens_e_infos', 'arguments' => {}, 'status' => 'invalid_arguments' }])
  end

  it 'gives up after too many rounds of tools' do
    request = stub_open_ai(open_ai_tool_call('duvidas_frequentes', { question: 'x' }))

    expect(described_class.call(message)).to eq(I18n.t('copilot.replies.not_understood'))
    expect(request).to have_been_requested.times(5)
    expect(message.reload).to have_attributes(input_tokens: 500, error_message: I18n.t('copilot.errors.too_many_rounds'))
  end

  it 'never sends a refused, empty or cut answer' do
    refusal = open_ai_payload([{ id: 'msg_1', type: 'message', role: 'assistant', content: [{ type: 'refusal', refusal: 'Não posso ajudar.' }] }])
    cut = open_ai_text('Pela met', status: 'incomplete', incomplete_details: { reason: 'max_output_tokens' })
    stub_open_ai(refusal, cut, open_ai_payload([]))

    errors = Array.new(3) do
      expect(described_class.call(message)).to eq(I18n.t('copilot.replies.not_understood'))
      message.error_message
    end
    expect(errors).to eq(['Não posso ajudar.', 'A IA não terminou a resposta (motivo: max_output_tokens).', 'A IA não terminou a resposta (motivo: -).'])
  end
end
