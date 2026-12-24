require 'rails_helper'

RSpec.describe WhatsappConversationsHelper do
  def text(html)
    Nokogiri::HTML.fragment(html).text.squish
  end

  describe '#whatsapp_message_content' do
    {
      'conversation' => 'Legenda', 'imageMessage' => 'Foto Legenda', 'videoMessage' => 'Vídeo Legenda', 'documentMessage' => 'Documento Legenda',
      'locationMessage' => 'Localização Legenda', 'contactMessage' => 'Contato Legenda', 'stickerMessage' => 'Figurinha Legenda',
      'reactionMessage' => 'Reação Legenda', 'pollCreationMessage' => 'Mensagem não reconhecida Legenda'
    }.each do |content_type, expected|
      it "describes a #{content_type}" do
        content = helper.whatsapp_message_content(build(:whatsapp_message, content_type:, body: 'Legenda'))

        expect(Nokogiri::HTML.fragment(content).css('p').map { |tag| tag.text.squish }.join(' ')).to eq(expected)
      end
    end

    it 'shows the transcription of an audio' do
      message = create(:whatsapp_message, content_type: 'audioMessage', body: nil)
      conversation = create(:copilot_conversation, contact: create(:copilot_contact, tenant: message.tenant))
      create(:copilot_message, conversation:, whatsapp_message: message, transcription: 'Cadê a carga?')

      expect(helper.whatsapp_message_content(message.reload)).to include('Áudio', 'Cadê a carga?')
    end

    it 'escapes the text of the message' do
      message = build(:whatsapp_message, body: '<script>alert(1)</script>')

      expect(helper.whatsapp_message_content(message)).to include('&lt;script&gt;')
      expect(helper.whatsapp_message_preview(message)).to include('&lt;script&gt;')
    end
  end

  describe '#whatsapp_message_status' do
    { 'pending' => 'Pendente', 'sent' => 'Enviada', 'failed' => 'Falhou', 'unknown' => 'Indefinida' }.each do |status_type, label|
      it "names the #{status_type} status" do
        expect(text(helper.whatsapp_message_status(build(:whatsapp_message, :sent, status_type:)))).to eq(label)
      end
    end

    it 'has no status for a received message' do
      expect(helper.whatsapp_message_status(build(:whatsapp_message))).to be_nil
    end
  end

  describe '#whatsapp_copilot_details' do
    it 'names every tool of the Copiloto, its result and the error, without the arguments' do
      tools_used = [{ name: 'ordens_e_infos', status: 'ok', arguments: { placa: 'ABC1D23' } }, { name: 'inventada', status: 'unknown_tool' }]
      message = create(:copilot_message, tools_used:, error_message: 'Sem saldo').whatsapp_message.reload

      expect(text(helper.whatsapp_copilot_details(message))).to eq(
        'Copiloto consultou Viagens e ordens: encontrouCopiloto consultou Outra consulta: não concluídaO Copiloto não conseguiu responder: Sem saldo',
      )
    end

    it 'shows nothing for a message without a lookup' do
      expect(helper.whatsapp_copilot_details(create(:copilot_message).whatsapp_message.reload)).to be_nil
      expect(helper.whatsapp_copilot_details(build(:whatsapp_message))).to be_nil
    end

    it 'has a subject for every tool of the Copiloto' do
      expect(Dashboard::Copilot::SUBJECTS).to match_array(Copilot::ExecuteToolCommand::TOOLS.keys.map(&:to_s))
    end
  end

  describe '#whatsapp_conversation_time' do
    before { travel_to Time.zone.local(2026, 12, 17, 10) }

    it 'shows the hour of today, yesterday or the date' do
      times = [Time.zone.local(2026, 12, 17, 9, 5), Time.zone.local(2026, 12, 16, 9), Time.zone.local(2026, 12, 1, 9)]

      expect(times.map { |sent_at| helper.whatsapp_conversation_time(build(:whatsapp_message, sent_at:)) }).to eq(%w[09:05 Ontem 01/12/2026])
    end
  end
end
