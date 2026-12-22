require 'rails_helper'

RSpec.describe CopilotConnectionsHelper do
  let(:manages) { true }

  before do
    allowed = manages
    helper.define_singleton_method(:can?) { |*| allowed }
    helper.define_singleton_method(:cannot?) { |*| !allowed }
  end

  def status_text(status, since: nil)
    connection = Copilot::CheckConnectionCommand::Result.new(status:, qr_code: nil, since:)

    Capybara.string(helper.copilot_connection_status(connection)).text.squish
  end

  it 'shows the connection only when the server is configured' do
    accounts = [nil, build(:evolution_account, api_key: nil), build(:evolution_account, instance_name: nil)]

    expect(accounts.map { |account| helper.copilot_connection_partial(account) }).to eq(%w[not_configured not_configured connection])
  end

  it 'describes each state of the connection' do
    expect(status_text(:open, since: Time.zone.local(2026, 12, 20, 8))).to include('Conectado', 'Desde 20/12/2026 08:00')
    expect(status_text(:closed)).to include('Desconectado', 'Gerar QR Code')
    expect(status_text(:reconnecting)).to include('Reconectando', 'Verificar novamente')
    expect(status_text(:connecting)).to eq('Conectando ao WhatsApp…')
    expect(Capybara.string(helper.copilot_connection_status(nil)).text).to include('Conexão indisponível', 'Verificar novamente')
  end

  context 'when the user can only read' do
    let(:manages) { false }

    it 'offers no way to connect' do
      expect(status_text(:closed)).not_to include('Gerar QR Code')
      expect(status_text(:connecting)).to include('Aguardando leitura')
    end
  end
end
