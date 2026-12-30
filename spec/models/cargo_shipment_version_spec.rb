require 'rails_helper'

RSpec.describe CargoShipmentVersion do
  let!(:tenant) { create(:tenant) }
  let!(:user) { create(:user, tenant:, name: 'Bruna Dona') }
  let!(:maringa) { create(:city, tenant:, name: 'Maringá', state: 'PR') }
  let!(:customer) { create(:atua_customer, tenant:, code: 7101, document: '12.345.678/0001-90', document_digits: '12345678000190') }
  let!(:driver) { create(:employee, tenant:, name: 'JOSÉ DA SILVA') }

  context 'when a signed-in user creates a shipment' do
    let!(:shipment) do
      PaperTrail.request(whodunnit: user.id) { create(:cargo_shipment, tenant:, origin_city: maringa, customer:, employee: driver) }
    end
    let(:version) { described_class.sole }

    it 'records the user, the tenant and the names of the references' do
      expect(version).to have_attributes(tenant:, item: shipment, user:, user_name: 'Bruna Dona', event: 'create')
      expect(version.reference_name('origin_city_id', maringa.id)).to eq('Maringá - PR')
      expect(version.reference_name('customer_code', 7101)).to eq('12.345.678/0001-90')
      expect(version.reference_name('employee_id', driver.id)).to eq('JOSÉ DA SILVA')
      expect(version.reference_name('negotiator_id', driver.id)).to be_nil
    end

    it 'keeps the name of the user after the user is removed' do
      user.destroy!

      expect(version.reload).to have_attributes(whodunnit: nil, user_name: 'Bruna Dona')
    end
  end

  context 'when the version is already recorded' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }
    let(:version) { described_class.sole }

    it 'cannot be changed nor removed' do
      expect { version.update!(user_name: 'Outra Pessoa') }.to raise_error(ActiveRecord::ReadOnlyRecord)
      expect { version.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)
      expect(described_class.count).to eq(1)
    end
  end

  it 'has a translated name for every reason' do
    expect(described_class.enum_options_for_select(:change_reason_type).map(&:first)).to eq(
      ['Solicitação do cliente', 'Solicitação da diretoria', 'Solicitação do motorista', 'Ajuste de logística', 'Problema mecânico',
       'Atraso na descarga anterior', 'Alteração de agendamento', 'Erro de programação', 'Falta de veículo da JR', 'Outro motivo'],
    )
  end

  context 'when the change has no user' do
    let!(:shipment) { create(:cargo_shipment, tenant:, origin_city: maringa) }

    it 'is recorded without a name' do
      expect(described_class.sole).to have_attributes(user: nil, user_name: nil)
    end
  end
end
