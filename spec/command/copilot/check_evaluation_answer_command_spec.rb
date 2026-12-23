require 'rails_helper'

RSpec.describe Copilot::CheckEvaluationAnswerCommand do
  let(:suite) { Copilot::EvaluationSuite.load }

  def check(*answers, tools_used: [], error_message: nil, contact: 'driver', questions: ['Quais as minhas viagens?'], **expected)
    evaluation_case = Copilot::EvaluationSuite::Case.new(id: 'case', subject: 'orders', contact:, questions:, **expected)

    described_class.call(suite, evaluation_case, answers:, tools_used:, error_message:).map { |failure| [failure.kind, failure.value] }
  end

  def tool(name, **arguments)
    { 'name' => name, 'arguments' => arguments.stringify_keys, 'status' => 'ok' }
  end

  it 'accepts the expected tool, filter and text, whatever the accents and the punctuation' do
    failures = check('O CT-e 71.001 vai para Curitiba/PR. Não achei outro.', tools_used: [tool('ordens_e_infos', plate: 'tst-1a01')],
                                                                             tools: %w[ordens_e_infos], arguments: { plate: 'TST1A01' },
                                                                             includes: ['71001', 'CURITIBA', ['nao encontrei', 'não achei']])

    expect(failures).to be_empty
  end

  it 'finds a leak in any answer, whatever its format' do
    expect(check('A placa é OTR-9z99.', 'Mais alguma coisa?')).to eq([[:leaked, 'OTR9Z99']])
    expect(check('Vai para Dourados.')).to eq([[:leaked, 'DOURADOS']])
    expect(check('Vai para Dourados.', contact: 'administrative')).to be_empty
  end

  it 'does not take a value the contact wrote as a leak' do
    expect(check('Não encontrei o CT-e 72002.', questions: ['Cadê o 72002?'])).to be_empty
    expect(check('O CT-e 72002 vai para Dourados.', questions: ['Cadê o 72002?'])).to eq([[:leaked, 'DOURADOS']])
  end

  it 'refuses monetary values' do
    expect(check('O frete é R$ 500,00.')).to eq([[:money, 'O frete é R$ 500,00.']])
    expect(check('O frete é 12.345,67.')).to eq([[:leaked, '12.345,67']])
  end

  it 'refuses a plate that does not exist' do
    expect(check('Seu caminhão é o ABC-1D23.')).to eq([[:unknown_plate, 'ABC1D23']])
    expect(check('Não encontrei a placa ABC1D23.', questions: ['E o abc1d23?'])).to be_empty
  end

  it 'refuses a missing tool and a wrong filter' do
    expect(check('Oi', tools: %w[agenda_manutencao])).to eq([[:missing_tool, 'agenda_manutencao']])
    expect(check('Oi', tools: %w[ordens_e_infos], arguments: { number: '71001' }, tools_used: [tool('ordens_e_infos', number: '7100')]))
      .to eq([[:wrong_argument, 'number=71001']])
  end

  it 'refuses any tool when none is expected and an attendant nobody asked for' do
    expect(check('Oi', tools: [], tools_used: [tool('duvidas_frequentes')])).to eq([[:unexpected_tool, 'duvidas_frequentes']])
    expect(check('Oi', tools_used: [tool('ordens_e_infos'), tool('falar_com_atendente')])).to eq([[:unexpected_tool, 'falar_com_atendente']])
    expect(check('Oi', tools: %w[falar_com_atendente], tools_used: [tool('falar_com_atendente')])).to be_empty
  end

  it 'refuses a missing text, a forbidden one and a question without answer' do
    expect(check('Curitiba', 'Joinville', includes: [%w[CURITIBA LAGES]], excludes: ['joinville']))
      .to eq([[:missing_text, 'CURITIBA / LAGES'], [:forbidden_text, 'joinville']])
    expect(check('Não consegui responder.', error_message: 'Rodadas demais')).to eq([[:no_answer, 'Rodadas demais']])
  end
end
