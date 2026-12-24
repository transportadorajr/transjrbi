require 'rails_helper'

RSpec.describe Whatsapp::BuildArchiveCommand do
  let!(:tenant) { create(:tenant) }
  let!(:failed) { create(:whatsapp_message, :sent, tenant:, status_type: :failed, error_message: "Recusada\npela API", body: "Linha 1\r\nLinha 2") }
  let!(:other_tenant_message) { create(:whatsapp_message, body: 'Outra empresa') }

  def build(ids)
    described_class.call(tenant, ids, StringIO.new).string
  end

  it 'writes the status and the error of a sent message on one line and its text below' do
    expect(build([failed.id])).to include('Enviada | Situação: Falhou').and include('Erro: Recusada pela API').and end_with("\n    Linha 1\n    Linha 2\n")
  end

  it 'never writes a message of another tenant' do
    expect(build([failed.id, other_tenant_message.id])).not_to include('Outra empresa')
  end
end
