require 'rails_helper'

RSpec.describe CargoShipmentHistory do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:, name: 'Bruna Dona') }
  let!(:driver) { create(:employee, tenant:, name: 'JOSÉ DA SILVA') }
  let!(:shipment) do
    PaperTrail.request(whodunnit: user.id) do
      create(:cargo_shipment, tenant:, weight_tons: 30, freight_rate_type: 'per_ton', freight_rate_cents: 100_00)
    end
  end

  def changes(**)
    described_class.new(shipment, **).rows.map { |row| [row.user_name, row.field, row.before, row.after] }
  end

  before { PaperTrail.request.whodunnit = user.id }
  after { PaperTrail.request.whodunnit = nil }

  it 'records who created the shipment' do
    expect(CargoShipmentVersion.sole).to have_attributes(tenant:, user:, user_name: 'Bruna Dona', event: 'create')
    expect(changes).to eq([['Bruna Dona', 'Cadastro da carga', nil, nil]])
  end

  it 'records the forwarding, the cancellation and the reopening with readable values, the newest first' do
    shipment.update!(employee: driver, plate: 'RHJ4E07', delivery_on: shipment.loading_on, delivery_time: '07:00')
    shipment.validate_cancel(reason_type: 'customer_request')
    shipment.validate_reopen

    expect(changes.first(2)).to eq([['Bruna Dona', 'Cancelada', 'Sim', 'Não'], ['Bruna Dona', 'Cancelada', 'Não', 'Sim']])
    expect(changes[2..-2]).to contain_exactly(
      ['Bruna Dona', 'Motorista', nil, 'JOSÉ DA SILVA'], ['Bruna Dona', 'Placa do cavalo', nil, 'RHJ4E07'],
      ['Bruna Dona', 'Data de entrega', nil, I18n.l(shipment.loading_on)], ['Bruna Dona', 'Horário de entrega', nil, '07h00']
    )
  end

  it 'keeps the names of the time of the change' do
    shipment.update!(employee: driver)
    driver.update!(name: 'OUTRO NOME')
    user.update!(name: 'Outra Pessoa')

    expect(changes.first).to eq(['Bruna Dona', 'Motorista', nil, 'JOSÉ DA SILVA'])
  end

  it 'shows the freight changes only when allowed' do
    shipment.update!(weight_tons: 40)

    expect(changes.first(1)).to eq([['Bruna Dona', 'Toneladas', '30', '40']])
    expect(changes.size).to eq(2)
    expect(changes(freight: true)).to include(['Bruna Dona', 'Valor total do frete', 'R$ 3.000,00', 'R$ 4.000,00'])
  end

  it 'shows the reason beside every field of the change and never beside the reopening' do
    shipment.update_with_reason!({ loading_on: shipment.loading_on + 1, delivery_on: shipment.loading_on + 2, weight_tons: 32 },
                                 reason_type: 'no_vehicle', reason_note: 'Sem sider')
    shipment.validate_cancel(reason_type: 'customer_request')
    shipment.validate_reopen

    expect(described_class.new(shipment).rows.map { |row| [row.field, row.reason] }).to contain_exactly(
      ['Cancelada', nil], ['Cancelada', 'Solicitação do cliente'], ['Data de carregamento', 'Falta de veículo da JR: Sem sider'],
      ['Data de entrega', 'Falta de veículo da JR: Sem sider'], ['Toneladas', 'Falta de veículo da JR: Sem sider'], ['Cadastro da carga', nil]
    )
  end

  it 'does not record a save without changes' do
    expect { shipment.save! }.not_to change(CargoShipmentVersion, :count)
  end
end
