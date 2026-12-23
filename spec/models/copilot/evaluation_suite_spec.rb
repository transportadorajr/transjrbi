require 'rails_helper'

RSpec.describe Copilot::EvaluationSuite do
  subject(:suite) { described_class.load }

  it 'has a unique id, a known subject and a contact of the scenario in every case' do
    contacts = suite.scenario.dig(:main, :contacts).keys.map(&:to_s)

    expect(suite.cases.map(&:id)).to eq(suite.cases.map(&:id).uniq)
    expect(suite.cases.map(&:subject).uniq).to match_array(described_class::SUBJECTS)
    expect(suite.cases.map(&:contact)).to all(be_in(contacts))
    expect(suite.cases.map(&:questions)).to all(be_present)
  end

  it 'covers every tool of the Copiloto and expects only the ones that exist' do
    expect(suite.cases.flat_map { |evaluation_case| Array(evaluation_case.tools) }.uniq).to match_array(Copilot::ExecuteToolCommand::TOOLS.keys)
  end

  it 'filters the cases by subject' do
    expect(suite.cases(subject: 'faq').map(&:subject).uniq).to eq(%w[faq])
    expect { suite.cases(subject: 'weather') }.to raise_error(ArgumentError, /weather.*orders, maintenance/)
  end

  it 'adds what nobody may see to what each contact may not see' do
    expect(suite.confidential('driver')).to include('EMP7C77', 'OTR9Z99')
    expect(suite.confidential('administrative')).to include('EMP7C77')
    expect(suite.confidential('administrative')).not_to include('OTR9Z99')
  end

  it 'knows every plate of the scenario' do
    expect(suite.plates).to contain_exactly('TST1A01', 'TST2B02', 'OTR9Z99', 'OTR8Y88', 'EMP7C77', 'EMP6D66')
  end

  it 'translates every subject' do
    expect(described_class::SUBJECTS).to all(satisfy { |subject| I18n.exists?("copilot.evaluation.subjects.#{subject}") })
  end
end
