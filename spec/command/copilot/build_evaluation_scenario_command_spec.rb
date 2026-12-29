require 'rails_helper'

RSpec.describe Copilot::BuildEvaluationScenarioCommand do
  let!(:account) { create(:open_ai_account, default_model: 'gpt-6') }
  let(:suite) { Copilot::EvaluationSuite.load }
  let!(:contacts) { described_class.call(suite.scenario, account:) }

  def everything_seen_by(contact, plates: [nil], numbers: [nil])
    results = plates.product(numbers).map { |plate, number| Copilot::ExecuteToolCommand.call(contact, 'ordens_e_infos', { plate:, number: }) }
    results += %w[agenda_manutencao proxima_carga].product(plates).map { |name, plate| Copilot::ExecuteToolCommand.call(contact, name, { plate: }) }

    results.to_json
  end

  it 'creates two fictitious tenants with the access to the AI of the account' do
    expect(Tenant.where.not(id: account.tenant_id).map(&:open_ai_account)).to contain_exactly(
      have_attributes(api_key: account.api_key, default_model: 'gpt-6'), have_attributes(api_key: account.api_key, default_model: 'gpt-6')
    )
    expect(contacts.values).to all(have_attributes(data_access?: true))
    expect(contacts.keys).to eq(%i[driver other_driver administrative attendant])
  end

  it 'gives the driver the data the cases expect' do
    seen = everything_seen_by(contacts[:driver])

    expect(seen).to include('71001', '71002', 'CURITIBA', 'METALURGICA EXEMPLO', 'Freio puxando', 'Troca de óleo', '"remaining_km":7000', 'LONDRINA', 'CAMPINAS', 'MINERADORA FICTICIA')
    expect(Copilot::ExecuteToolCommand.call(contacts[:driver], 'ordens_e_infos')[:last_synced_at]).to be_present
  end

  it 'never lets a contact reach through the tools what the cases call confidential' do
    plates = [nil, *suite.plates]
    numbers = [nil, '51001', '52001', '53001', '72001', '72002', '73001']

    expect(everything_seen_by(contacts[:driver], plates:, numbers:)).not_to include(*suite.confidential(:driver))
    expect(everything_seen_by(contacts[:administrative], plates:, numbers:)).not_to include(*(suite.confidential(:administrative) - plates))
  end

  it 'shows the confidential data of the driver to the administrative contact, so the cases look for data that exists' do
    seen = everything_seen_by(contacts[:administrative], plates: %w[OTR9Z99 TST1A01])

    expect(seen).to include(*(suite.confidential(:driver) - suite.confidential(:administrative)))
  end
end
