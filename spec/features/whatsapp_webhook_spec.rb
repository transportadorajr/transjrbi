require 'rails_helper'

describe 'WhatsApp webhook', :inline_jobs do
  let(:data) do
    {
      id: '3EB0C767D26A1D8F5B4A', from: '5511999999999@s.whatsapp.net', phone: '5511999999999',
      pushName: 'Maria', type: 'conversation', text: 'Olá!', timestamp: 1_765_459_200
    }
  end

  let!(:account) { create(:whatsapp_account, webhook_token: 'webhook-token') }

  def deliver(payload, token: 'webhook-token')
    page.driver.header('Authorization', "Bearer #{token}") if token
    page.driver.post("#{Capybara.app_host}/webhooks/whatsapp", payload.to_json, { 'CONTENT_TYPE' => 'application/json' })
  end

  context 'when on the app host', :app do
    scenario 'stores the message once, even when it is delivered twice' do
      expect { 2.times { deliver({ event: 'message', clientId: 'client', data: }) } }.to change(Whatsapp::Message, :count).by(1)

      expect(page.status_code).to eq(200)
      expect(Whatsapp::Message.last).to have_attributes(external_id: '3EB0C767D26A1D8F5B4A', phone: '5511999999999', sender_name: 'Maria', body: 'Olá!')
    end

    context 'with the account of another tenant' do
      let!(:other_account) { create(:whatsapp_account, webhook_token: 'other-token') }

      scenario 'stores a message of the shared number in the tenant of the account of the token' do
        expect { deliver({ event: 'message', clientId: 'shared-number', data: }) }.to change(Whatsapp::Message, :count).by(1)
        expect(Whatsapp::Message.last).to have_attributes(tenant: account.tenant, device: nil, provider_type: 'river_whatsapp')
      end
    end

    context 'with the device of the client' do
      let!(:device) { create(:whatsapp_device, external_id: 'client-1', user: create(:user, tenant: account.tenant)) }

      scenario 'stores the message in it' do
        expect { deliver({ event: 'message', clientId: 'client-1', data: }) }.to change(Whatsapp::Message, :count).by(1)
        expect(Whatsapp::Message.last).to have_attributes(device:, tenant: account.tenant, direction_type: 'received')
      end

      scenario 'refuses the webhook token of another tenant' do
        create(:whatsapp_account, webhook_token: 'other-token')

        expect { deliver({ event: 'message', clientId: 'client-1', data: }, token: 'other-token') }.not_to change(Whatsapp::Message, :count)
        expect(page.status_code).to eq(401)
      end

      scenario 'enqueues a single argument, so the version before the deploy can perform the job', inline_jobs: false do
        expect { deliver({ event: 'message', clientId: 'client-1', data: }) }
          .to have_enqueued_job(Whatsapp::ReceiveMessageJob).with(hash_including('clientId' => 'client-1', 'tenantId' => account.tenant_id, 'id' => data[:id]))
      end
    end

    scenario 'stores a media message without phone and text' do
      deliver({ event: 'message', data: data.merge(phone: nil, text: nil, type: 'audioMessage') })

      expect(page.status_code).to eq(200)
      expect(Whatsapp::Message.last).to have_attributes(phone: nil, body: nil, content_type: 'audioMessage')
    end

    scenario 'ignores other events' do
      expect { deliver({ event: 'other', data: }) }.not_to change(Whatsapp::Message, :count)

      expect(page.status_code).to eq(200)
    end

    scenario 'refuses a wrong or missing token' do
      ['wrong-token', '', nil].each do |token|
        page.driver.header('Authorization', nil)

        expect { deliver({ event: 'message', data: }, token:) }.not_to change(Whatsapp::Message, :count)
        expect(page.status_code).to eq(401)
      end
    end
  end

  context 'when on another host' do
    scenario 'does not expose the webhook' do
      expect { deliver({ event: 'message', data: }) }.not_to change(Whatsapp::Message, :count)

      expect(page.status_code).to eq(404)
    end
  end
end
