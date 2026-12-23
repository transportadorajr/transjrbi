require 'rails_helper'

describe 'Copilot conversation', :app, :inline_jobs do
  let(:media_url) { 'https://whatsapp.example.test/chat/getBase64FromMediaMessage/copiloto-jr' }
  let(:phone) { '5511980000001' }

  def deliver(message, type: 'conversation', id: 'MSG1', phone: self.phone)
    key = { remoteJid: "#{phone}@s.whatsapp.net", fromMe: false, id: }
    data = { key:, pushName: 'João', message:, messageType: type, messageTimestamp: Time.current.to_i }
    page.driver.header('Authorization', 'Bearer webhook-token')
    page.driver.post(
      "#{Capybara.app_host}/webhooks/evolution", { event: 'messages.upsert', instance: 'copiloto-jr', data: }.to_json, { 'CONTENT_TYPE' => 'application/json' }
    )
  end

  def stub_media(content, content_type)
    stub_request(:post, media_url).to_return(
      status: 201, body: { mediaType: 'media', mimetype: content_type, base64: [content].pack('m0'), buffer: nil }.to_json,
      headers: { 'Content-Type' => 'application/json' }
    )
  end

  def expect_reply(text, times: 1)
    expect(send_request.with(body: { number: phone, text: })).to have_been_requested.times(times)
  end

  def tool_output
    JSON.parse(open_ai_requests.flat_map { |request| request['input'] }.find { |item| item['type'] == 'function_call_output' }['output'])
  end

  context 'with a tenant that still sends through river-whatsapp' do
    let!(:tenant) { create(:tenant) }
    let!(:evolution_account) { create(:evolution_account, tenant:) }
    let!(:open_ai_account) { create(:open_ai_account, tenant:) }
    let!(:send_request) do
      stub_request(:post, 'https://whatsapp.example.test/message/sendText/copiloto-jr')
        .to_return { { status: 201, body: { key: { id: SecureRandom.hex } }.to_json, headers: { 'Content-Type' => 'application/json' } } }
    end

    let!(:typing_request) do
      stub_request(:post, 'https://whatsapp.example.test/chat/sendPresence/copiloto-jr')
        .to_return(status: 201, body: { presence: 'composing' }.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    context 'with a driver' do
      let!(:contact) { create(:copilot_contact, :driver, tenant:, phone:) }
      let!(:document) { create(:atua_transport_document, tenant:, driver_code: contact.driver.code, issued_at: 1.day.ago) }
      let!(:other_document) { create(:atua_transport_document, tenant:, driver_code: contact.driver.code + 1, issued_at: 1.day.ago) }

      scenario 'answers a text with the data of the tool, once, through the Evolution API' do
        stub_open_ai(open_ai_tool_call('ordens_e_infos', { plate: nil, number: document.number.to_s }), open_ai_text('Seu CT-e está em viagem.'))

        2.times { deliver({ conversation: 'Cadê meu CT-e?' }) }

        expect_reply('Seu CT-e está em viagem.')
        expect(tool_output['documents_without_manifest'].pluck('number')).to eq([document.number])
        expect(Copilot::Message.sole).to have_attributes(
          tenant:, input_tokens: 200, output_tokens: 20, error_message: nil,
          tools_used: [{ 'name' => 'ordens_e_infos', 'arguments' => { 'plate' => nil, 'number' => document.number.to_s }, 'status' => 'ok' }]
        )
        expect(Copilot::Message.sole.reply).to have_attributes(status_type: 'sent', provider_type: 'evolution', body: 'Seu CT-e está em viagem.')
      end

      scenario 'answers an audio by its transcription, without keeping the audio' do
        stub_media("OggS\x00audio".b, 'audio/ogg; codecs=opus')
        transcription = stub_transcription('Quando é a manutenção do meu caminhão?')
        stub_open_ai(open_ai_text('Não encontrei manutenção marcada.'))

        deliver({ audioMessage: { seconds: 4 } }, type: 'audioMessage')

        expect_reply('Não encontrei manutenção marcada.')
        expect(transcription).to have_been_requested.once
        expect(open_ai_requests.sole['input'].last).to eq('role' => 'user', 'content' => 'Quando é a manutenção do meu caminhão?')
        expect(Copilot::Message.sole.transcription).to eq('Quando é a manutenção do meu caminhão?')
        expect(Admin::HttpRequest.all.map(&:attributes).to_json).not_to include(["OggS\x00audio".b].pack('m0'))
      end

      scenario 'reads a photo, but never answers with the data of another driver' do
        stub_media("\xFF\xD8photo".b, 'image/jpeg')
        stub_open_ai(open_ai_tool_call('ordens_e_infos', { plate: nil, number: other_document.number.to_s }), open_ai_text('Não encontrei esse CT-e.'))

        deliver({ imageMessage: { caption: 'E esse?' } }, type: 'imageMessage')

        expect_reply('Não encontrei esse CT-e.')
        data_url = "data:image/jpeg;base64,#{["\xFF\xD8photo".b].pack('m0')}"
        expect(open_ai_requests.first['input'].last['content']).to eq(
          [{ 'type' => 'input_text', 'text' => '[foto] E esse?' }, { 'type' => 'input_image', 'image_url' => data_url, 'detail' => 'high' }],
        )
        expect(tool_output['status']).to eq('not_found')
        expect(Admin::HttpRequest.all.map(&:attributes).to_json).not_to include(["\xFF\xD8photo".b].pack('m0'))
      end

      scenario 'asks for a readable message when the audio cannot be downloaded' do
        stub_request(:post, media_url).to_return(status: 400, body: { response: { message: ['Cannot read properties'] } }.to_json)

        deliver({ audioMessage: { seconds: 4 } }, type: 'audioMessage')

        expect_reply('Não consegui entender esse áudio. Pode gravar de novo ou escrever a sua dúvida?')
        expect(Copilot::Message.sole.error_message).to include('HTTP 400')
      end

      scenario 'tells that it cannot read a document and ignores a reaction' do
        deliver({ documentMessage: { fileName: 'cte.pdf' } }, type: 'documentMessage')
        deliver({ reactionMessage: { text: '👍' } }, type: 'reactionMessage', id: 'MSG2')

        expect_reply('Ainda não consigo ler esse tipo de mensagem. Pode mandar por texto, áudio ou foto?')
        expect(send_request).to have_been_requested.once
        expect(Whatsapp::Message.received.count).to eq(2)
      end

      scenario 'continues the conversation with the previous messages' do
        stub_open_ai(open_ai_text('Qual é a placa?'), open_ai_text('Certo.'))

        deliver({ conversation: 'Tem manutenção?' })
        deliver({ conversation: 'ABC1D23' }, id: 'MSG2')

        expect(open_ai_requests.last['input'].pluck('role', 'content'))
          .to eq([['user', 'Tem manutenção?'], ['assistant', 'Qual é a placa?'], ['user', 'ABC1D23']])
        expect(Copilot::Conversation.count).to eq(1)
      end

      scenario 'splits a long answer, typing before each part, and remembers it whole' do
        parts = ["Viagem: #{'a' * 390}", "Entrega: #{'b' * 390}"]
        stub_open_ai(open_ai_text(parts.join("\n\n")), open_ai_text('Certo.'))

        deliver({ conversation: 'Como estão as minhas viagens?' })
        deliver({ conversation: 'Obrigado' }, id: 'MSG2')

        parts.each { |part| expect_reply(part) }
        expect(typing_request).to have_been_requested.times(3)
        expect(Whatsapp::Message.sent.order(:id).pluck(:body, :status_type)).to eq([*parts, 'Certo.'].map { |body| [body, 'sent'] })
        expect(open_ai_requests.last['input'][1]).to include('role' => 'assistant', 'content' => parts.join("\n"))
      end

      context 'with an administrative contact to warn' do
        let!(:attendant) { create(:copilot_contact, tenant:, phone: '5511980000009') }

        def expect_notification(reason)
          body = { number: attendant.phone, text: a_string_including(contact.name, '+55 11 98000-0001', "Motivo: #{reason}") }
          expect(send_request.with(body: hash_including(body))).to have_been_requested.once
        end

        scenario 'warns the attendant when the AI understands the request, once even if the AI fails afterwards' do
          stub_open_ai(
            open_ai_tool_call('falar_com_atendente', { reason: 'Descarga' }), *Array.new(3) { open_ai_error(503) },
            open_ai_tool_call('falar_com_atendente', { reason: 'Descarga' }), open_ai_text('Avisei o administrativo, alguém vai responder você.')
          )

          deliver({ conversation: 'Quero falar com alguém sobre a descarga' })

          expect_notification('Descarga')
          expect_reply('Avisei o administrativo, alguém vai responder você.')
          expect(Copilot::Message.sole.tools_used.pluck('status')).to eq(%w[requested already_requested])
        end

        scenario 'warns the attendant and confirms it to the contact by the command, without calling the AI' do
          deliver({ conversation: 'Falar com atendente' })

          expect_notification('não informado')
          expect_reply(I18n.t('copilot.replies.attendant_requested'))
          expect(open_ai_requests).to be_empty
        end
      end

      scenario 'warns once a contact that sends too many messages, without calling the AI for them' do
        allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
        stub_open_ai(*Array.new(10) { open_ai_text('Certo.') })

        freeze_time { 12.times { |index| deliver({ conversation: 'Oi' }, id: "MSG#{index}") } }

        expect_reply('Certo.', times: 10)
        expect_reply('Recebi muitas mensagens seguidas. Espere um minuto e mande de novo, por favor.')
        expect(Copilot::Message.count).to eq(10)
        expect(Whatsapp::Message.received.count).to eq(12)
      end
    end

    context 'with the same phone registered only in another tenant' do
      let!(:other_contact) { create(:copilot_contact, phone:) }

      scenario 'answers that the number is not registered, without calling the AI, and keeps the attempt' do
        deliver({ conversation: 'Oi' })

        expect_reply(I18n.t('copilot.replies.unregistered'))
        expect(open_ai_requests).to be_empty
        expect(Copilot::Message.count).to eq(0)
        expect(Whatsapp::Message.received.sole).to have_attributes(tenant:, phone:, sender_name: 'João', body: 'Oi')
      end
    end
  end
end
