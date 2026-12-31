require 'rails_helper'

describe 'Evolution webhook', :inline_jobs do
  let(:key) { { remoteJid: '5511999999999@s.whatsapp.net', fromMe: false, id: '3EB0C767D26A1D8F5B4A' } }
  let(:data) do
    { key:, pushName: 'Maria', message: { conversation: 'Olá!' }, messageType: 'conversation', messageTimestamp: 1_765_459_200 }
  end

  def deliver(event, data, token: 'webhook-token', instance: 'copiloto-jr', date_time: '2026-12-21T10:00:00.000Z')
    page.driver.header('Authorization', token && "Bearer #{token}")
    payload = { event:, instance:, data:, date_time:, apikey: 'instance-token' }
    page.driver.post("#{Capybara.app_host}/webhooks/evolution", payload.to_json, { 'CONTENT_TYPE' => 'application/json' })
  end

  context 'with an Evolution instance' do
    let!(:tenant) { create(:tenant) }
    let!(:instance) { create(:evolution_instance, tenant:) }
    let!(:send_request) do
      stub_request(:post, 'https://whatsapp.example.test/message/sendText/copiloto-jr')
        .to_return(status: 201, body: { key: { id: 'REPLY1' } }.to_json, headers: { 'Content-Type' => 'application/json' })
    end

    context 'when on the app host', :app do
      scenario 'stores the message once, even when it is delivered twice, without answering it while the AI is not configured' do
        expect { 2.times { deliver('messages.upsert', data) } }.to change(Whatsapp::Message, :count).by(1)

        expect(page.status_code).to eq(200)
        expect(Whatsapp::Message.last).to have_attributes(
          tenant:, provider_type: 'evolution', direction_type: 'received', external_id: '3EB0C767D26A1D8F5B4A',
          phone: '5511999999999', sender_name: 'Maria', body: 'Olá!', sent_at: Time.zone.at(1_765_459_200)
        )
        expect(send_request).not_to have_been_requested
      end

      scenario 'ignores own messages, groups, status and channels' do
        ignored = [
          { fromMe: true }, { remoteJid: '120363@g.us' }, { remoteJid: 'status@broadcast' }, { remoteJid: '120363@newsletter' }
        ]

        ignored.each do |attributes|
          expect { deliver('messages.upsert', data.merge(key: key.merge(attributes))) }.not_to change(Whatsapp::Message, :count)
          expect(page.status_code).to eq(200)
        end
      end

      scenario 'ignores other events' do
        expect { deliver('chats.upsert', [data]) }.not_to change(Whatsapp::Message, :count)
        expect(page.status_code).to eq(200)
      end

      scenario 'keeps the instance token out of the enqueued job', inline_jobs: false do
        deliver('messages.upsert', data)

        expect(Whatsapp::ReceiveMessageJob).to have_been_enqueued.with(hash_including('id' => key[:id], 'tenantId' => tenant.id, 'provider' => 'evolution'))
        expect(enqueued_jobs.pluck('arguments').to_s).not_to include('instance-token')
      end

      scenario 'records the connection and its drop' do
        deliver('connection.update', { state: 'open', statusReason: 200 })
        expect(instance.reload).to be_connection_open

        deliver('connection.update', { state: 'close', statusReason: 401 }, date_time: '2026-12-21T10:01:00.000Z')
        expect(page.status_code).to eq(200)
        expect(instance.reload).to be_connection_closed
      end

      scenario 'refuses a wrong or missing token and another instance' do
        attempts = [{ token: 'wrong-token' }, { token: '' }, { token: nil }, { instance: 'other' }]

        attempts.each do |attributes|
          expect { deliver('messages.upsert', data, **attributes) }.not_to change(Whatsapp::Message, :count)
          expect(page.status_code).to eq(401)
        end
      end

      context 'with the instance of another tenant' do
        let!(:other_instance) { create(:evolution_instance, webhook_token: 'other-token') }

        scenario 'stores the message in the tenant of the token' do
          deliver('messages.upsert', data, token: 'other-token')

          expect(Whatsapp::Message.sole.tenant).to eq(other_instance.tenant)
        end
      end
    end

    context 'with a number of a team on the same tenant and the AI configured', :app do
      let!(:open_ai_account) { create(:open_ai_account, tenant:) }
      let!(:team_instance) { create(:evolution_instance, :team, tenant:) }

      scenario 'stores the message in the number of the team, without answering it', inline_jobs: false do
        perform_enqueued_jobs(only: Whatsapp::ReceiveMessageJob) { deliver('messages.upsert', data, instance: 'financeiro', token: 'team-webhook-token') }

        expect(Whatsapp::Message.sole).to have_attributes(tenant:, evolution_instance: team_instance, direction_type: 'received')
        expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
      end

      scenario 'records the connection only of the number of the event' do
        deliver('connection.update', { state: 'open', statusReason: 200 }, instance: 'financeiro', token: 'team-webhook-token')

        expect(team_instance.reload).to be_connection_open
        expect(instance.reload.connection_status_type).to be_nil
      end

      scenario 'refuses the token of another number' do
        expect { deliver('messages.upsert', data, instance: 'financeiro') }.not_to change(Whatsapp::Message, :count)
        expect(page.status_code).to eq(401)
      end
    end

    context 'when on another host' do
      scenario 'does not expose the webhook' do
        expect { deliver('messages.upsert', data) }.not_to change(Whatsapp::Message, :count)
        expect(page.status_code).to eq(404)
      end
    end
  end
end
