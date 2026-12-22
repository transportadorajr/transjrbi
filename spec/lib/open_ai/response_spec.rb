require 'rails_helper'

RSpec.describe OpenAi::Response do
  it 'joins the text of every message' do
    response = described_class.new(
      'output' => [
        { 'type' => 'reasoning', 'id' => 'rs_1', 'summary' => [] },
        { 'type' => 'message', 'content' => [{ 'type' => 'output_text', 'text' => 'Olá, ' }, { 'type' => 'output_text', 'text' => 'motorista!' }] },
      ],
    )

    expect(response).to have_attributes(text: 'Olá, motorista!', tool_calls: [], refusal: nil, refused?: false)
  end

  it 'maps the output to entities that keep the original payload' do
    item = { 'type' => 'reasoning', 'id' => 'rs_1', 'encrypted_content' => 'encrypted-reasoning' }
    output = described_class.new('output' => [item]).output

    expect(output).to all(be_a(OpenAi::OutputItem))
    expect(output.map { |entity| Entity.serialize(entity) }).to eq([item])
  end

  it 'reads a refusal' do
    response = described_class.new('output' => [{ 'type' => 'message', 'content' => [{ 'type' => 'refusal', 'refusal' => 'Não posso ajudar.' }] }])

    expect(response).to have_attributes(text: nil, refusal: 'Não posso ajudar.', refused?: true)
  end

  it 'has no text nor tool calls without an output' do
    expect(described_class.new).to have_attributes(text: nil, tool_calls: [], usage: nil)
  end
end
