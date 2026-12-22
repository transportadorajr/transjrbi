require 'rails_helper'

RSpec.describe OpenAi::ToolCall do
  it 'decodes the arguments' do
    tool_call = described_class.new(call_id: 'call_1', name: 'ordens_e_infos', encoded_arguments: '{"plate":"ABC1D23","number":null}')

    expect(tool_call).to have_attributes(call_id: 'call_1', name: 'ordens_e_infos', arguments: { 'plate' => 'ABC1D23', 'number' => nil })
  end

  it 'raises an error when the arguments are not a JSON object' do
    ['{"plate":', '[]', nil].each do |encoded_arguments|
      expect { described_class.new(name: 'ordens_e_infos', encoded_arguments:).arguments }
        .to raise_error(OpenAi::InvalidArgumentsError, 'A OpenAI chamou a ferramenta ordens_e_infos com argumentos inválidos.')
    end
  end
end
