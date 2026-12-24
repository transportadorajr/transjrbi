require 'rails_helper'

RSpec.describe Whatsapp::ArchiveExpiredMessagesCommand do
  let(:archive) { R2.disk_root.join(tenant.id.to_s, described_class.call(tenant)).read }

  before { travel_to(Time.zone.local(2027, 7, 1, 3, 15)) }

  context 'with expired messages' do
    let!(:tenant) { create(:tenant, trade_name: 'TransJR') }
    let!(:device) { create(:whatsapp_device, user: create(:user, tenant:, name: 'Ana Souza')) }
    let!(:personal) do
      create(:whatsapp_message, tenant:, device:, external_id: 'id-2', sender: '5511900000002@s.whatsapp.net', phone: '5511900000002', sender_name: 'Maria',
                                body: "Oi!\n01/01/2027 | Enviada", sent_at: Time.zone.local(2026, 12, 20, 10))
    end
    let!(:audio) do
      create(:whatsapp_message, tenant:, external_id: 'id-1', sender: '1@lid', phone: nil, sender_name: nil, body: nil, content_type: 'audioMessage',
                                sent_at: Time.zone.local(2026, 12, 19, 9, 30, 15))
    end
    let!(:reply) do
      create(:whatsapp_message, :sent, tenant:, external_id: 'id-3', phone: '5511900000001', body: 'Em viagem.', sent_at: Time.zone.local(2026, 12, 21))
    end
    let!(:recent) { create(:whatsapp_message, tenant:, sent_at: 180.days.ago) }
    let!(:other_tenant_message) { create(:whatsapp_message, sent_at: 1.year.ago) }
    let!(:conversation) { create(:copilot_conversation, contact: create(:copilot_contact, tenant:)) }

    before do
      create(:copilot_message, conversation:, whatsapp_message: audio, transcription: 'Onde está a carga?')
      Whatsapp::Message.where(id: personal.id).update_all("provider_type = 'river_whatsapp'")
    end

    it 'saves them in chronological order, with the owner of the number and the transcription, indenting the text' do
      expect(archive).to eq(<<~TEXT)
        Mensagens de WhatsApp de TransJR | Total: 3 | Arquivo gerado em 01/07/2027 03:15:00 -0300

        19/12/2026 09:30:15 -0300 | Recebida | Telefone: 1@lid | Tipo: audioMessage | ID: id-1
            Transcrição: Onde está a carga?

        20/12/2026 10:00:00 -0300 | Recebida | Telefone: 5511900000002 | Contato: Maria | Número do usuário: Ana Souza | Tipo: conversation | ID: id-2
            Oi!
            01/01/2027 | Enviada

        21/12/2026 00:00:00 -0300 | Enviada | Situação: #{reply.status_type_name} | Telefone: 5511900000001 | Tipo: conversation | ID: id-3
            Em viagem.
      TEXT
    end

    it 'deletes only the saved ones, with what the AI did' do
      described_class.call(tenant)

      expect(Whatsapp::Message.all).to contain_exactly(recent, other_tenant_message)
      expect(Copilot::Message.count).to eq(0)
    end

    it 'keeps the file of a month when it archives the next one, naming both after the period of the messages' do
      first_key = described_class.call(tenant)
      travel_to(1.month.from_now)

      expect(first_key).to match(%r{\Awhatsapp_messages/2026-12-19_2026-12-21_\h{16}\.txt\z})
      expect(described_class.call(tenant)).to start_with('whatsapp_messages/2027-01-02_2027-01-02_')
      expect(R2.disk_root.join(tenant.id.to_s, first_key).read).to include('id-1', 'id-2', 'id-3')
      expect(Whatsapp::Message.all).to eq([other_tenant_message])
    end

    it 'replaces its own file when the messages could not be deleted after the upload' do
      allow(Whatsapp::Message).to receive(:transaction).and_raise(ActiveRecord::ConnectionFailed)
      expect { described_class.call(tenant) }.to raise_error(ActiveRecord::ConnectionFailed)
      allow(Whatsapp::Message).to receive(:transaction).and_call_original

      key = described_class.call(tenant)

      expect(R2.disk_root.join(tenant.id.to_s).glob('**/*.txt')).to eq([R2.disk_root.join(tenant.id.to_s, key)])
      expect(Whatsapp::Message.all).to contain_exactly(recent, other_tenant_message)
    end

    it 'deletes nothing when the file cannot be saved' do
      allow(R2::Client).to receive(:for).with(tenant).and_return(instance_double(R2::Client).tap { |client| allow(client).to receive(:upload).and_raise(R2::RequestError) })

      expect { described_class.call(tenant) }.to raise_error(R2::RequestError).and not_change(Whatsapp::Message, :count)
      expect(Copilot::Message.count).to eq(1)
    end
  end

  context 'without expired messages' do
    let!(:tenant) { create(:tenant) }
    let!(:recent) { create(:whatsapp_message, tenant:) }

    it 'saves no file' do
      allow(R2::Client).to receive(:for)

      expect(described_class.call(tenant)).to be_nil
      expect(R2::Client).not_to have_received(:for)
      expect(Whatsapp::Message.all).to eq([recent])
    end
  end
end
