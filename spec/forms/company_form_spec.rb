require 'rails_helper'

RSpec.describe CompanyForm do
  let(:tenant) { create(:tenant, name: 'Teste Ltda', trade_name: 'Teste', legal_id: '11.111.111/0001-11') }

  describe '.for_tenant' do
    it 'fills the form with the tenant data' do
      form = described_class.for_tenant(tenant)

      expect(form).to have_attributes(name: 'Teste Ltda', trade_name: 'Teste', legal_id: '11.111.111/0001-11')
      expect(form).to be_persisted
    end
  end

  describe '#save' do
    it 'updates the tenant with the normalized data' do
      form = described_class.for_tenant(tenant)
      form.assign_attributes(name: ' Transportadora  JR Ltda ', trade_name: ' TransJR ', legal_id: ' 33.333.333/0001-33 ')

      expect(form.save).to be(true)
      expect(tenant.reload).to have_attributes(name: 'Transportadora JR Ltda', trade_name: 'TransJR', legal_id: '33.333.333/0001-33')
    end

    it 'does not change the Atua account of the tenant' do
      account = create(:atua_account, tenant:, url: 'https://teste.atua.com.br')
      form = described_class.for_tenant(tenant)
      form.name = 'Outro Nome Ltda'

      expect(form.save).to be(true)
      expect(account.reload.url).to eq('https://teste.atua.com.br')
    end

    it 'rejects the data without the required fields' do
      form = described_class.for_tenant(tenant)
      form.assign_attributes(name: ' ', trade_name: '', legal_id: '')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly(
        'Razão social não pode ficar em branco', 'Nome fantasia não pode ficar em branco', 'CNPJ não pode ficar em branco'
      )
      expect(tenant.reload.name).to eq('Teste Ltda')
    end

    it 'rejects a legal id of another tenant' do
      other_tenant = create(:tenant, legal_id: '22.222.222/0001-22')
      form = described_class.for_tenant(tenant)
      form.legal_id = other_tenant.legal_id

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly('CNPJ já está em uso')
    end
  end
end
