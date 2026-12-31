require 'rails_helper'

RSpec.describe CopilotConnectionsHelper do
  let(:manages) { true }
  let(:instance) { build_stubbed(:evolution_instance) }

  before do
    allowed = manages
    helper.define_singleton_method(:can?) { |*| allowed }
    helper.define_singleton_method(:cannot?) { |*| !allowed }
  end

  def status_text(status, since: nil)
    connection = Copilot::CheckConnectionCommand::Result.new(status:, qr_code: nil, since:)

    Capybara.string(helper.copilot_connection_status(connection, instance)).text.squish
  end

  it 'shows the connection only when the server is configured' do
    accounts = [nil, build(:evolution_account, api_key: nil), build(:evolution_account)]

    expect(accounts.map { |account| helper.copilot_connection_partial(account) }).to eq(%w[not_configured not_configured connection])
  end

  it 'describes each state of the connection' do
    expect(status_text(:open, since: Time.zone.local(2026, 12, 20, 8))).to include('Conectado', 'Desde 20/12/2026 08:00', 'Desconectar')
    expect(status_text(:closed)).to include('Desconectado', 'Gerar QR Code')
    expect(status_text(:reconnecting)).to include('Reconectando', 'Verificar novamente')
    expect(status_text(:connecting)).to eq('Conectando ao WhatsApp…')
    expect(Capybara.string(helper.copilot_connection_status(nil, instance)).text).to include('Conexão indisponível', 'Verificar novamente')
  end

  it 'keeps watching only a connection that may change by itself' do
    watched = %i[open closed waiting reconnecting failed].select { |state| helper.copilot_connection_polling_data(state).present? }

    expect(watched).to eq(%i[open reconnecting])
  end

  context 'when the user can only read' do
    let(:manages) { false }

    it 'offers no way to connect nor to disconnect' do
      expect(status_text(:open)).not_to include('Desconectar')
      expect(status_text(:closed)).not_to include('Gerar QR Code')
      expect(status_text(:connecting)).to include('Aguardando leitura')
    end
  end

  it 'draws the QR code as an embedded image' do
    image = Capybara.string(helper.copilot_qr_code_tag('2@code')).find('img')

    expect(image[:alt]).to eq('QR Code para conectar o WhatsApp')
    expect(Base64.decode64(image[:src].delete_prefix('data:image/svg+xml;base64,'))).to include('<svg')
  end
end
