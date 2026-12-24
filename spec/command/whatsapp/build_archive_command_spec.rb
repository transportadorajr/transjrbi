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

  it 'refuses to build a file missing any message, such as one of another tenant or already deleted' do
    io = StringIO.new

    expect { described_class.call(tenant, [failed.id, other_tenant_message.id], io) }
      .to raise_error(Whatsapp::IncompleteArchiveError, 'O arquivo das mensagens do WhatsApp ficou incompleto: 1 de 2 mensagens. Nada foi apagado.')
    expect(io.string).not_to include('Outra empresa')
  end
end
