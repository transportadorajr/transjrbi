require 'rails_helper'

RSpec.describe Whatsapp::ReceiveMessageCommand do
  let!(:instance) { create(:evolution_instance) }
  let(:tenant) { instance.tenant }
  let(:payload) do
    {
      'id' => '3EB0C767D26A1D8F5B4A', 'from' => '5511999999999@s.whatsapp.net', 'phone' => '5511999999999',
      'pushName' => 'Maria', 'type' => 'conversation', 'text' => 'Olá!', 'timestamp' => 1_765_459_200,
      'tenantId' => tenant.id, 'instanceId' => instance.id, 'provider' => 'evolution'
    }
  end

  it 'stores the message, without answering it while the AI is not configured' do
    expect { described_class.call(payload) }.to change(Whatsapp::Message, :count).by(1)
    expect(Whatsapp::Message.last).to have_attributes(
      external_id: '3EB0C767D26A1D8F5B4A', sender: '5511999999999@s.whatsapp.net', phone: '5511999999999', sender_name: 'Maria',
      content_type: 'conversation', body: 'Olá!', sent_at: Time.zone.at(1_765_459_200), tenant:, evolution_instance: instance,
      provider_type: 'evolution', status_type: nil
    )
    expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
  end

  it 'returns the stored message when the same one is received again' do
    message = described_class.call(payload)

    expect { expect(described_class.call(payload)).to eq(message) }.not_to change(Whatsapp::Message, :count)
  end

  it 'refuses a message without a tenant' do
    expect { described_class.call(payload.except('tenantId')) }
      .to raise_error(ActiveRecord::RecordInvalid).and not_change(Whatsapp::Message, :count)
  end

  it 'stores a message enqueued by the previous version in the default number' do
    expect(described_class.call(payload.except('instanceId'))).to have_attributes(tenant:, evolution_instance: instance)
  end

  context 'with a number of another tenant' do
    let!(:other_instance) { create(:evolution_instance) }

    it 'refuses the message' do
      expect { described_class.call(payload.merge('instanceId' => other_instance.id)) }
        .to raise_error(ActiveRecord::RecordInvalid).and not_change(Whatsapp::Message, :count)
    end
  end

  context 'with the AI configured' do
    let!(:open_ai_account) { create(:open_ai_account, tenant:) }

    it 'answers only the first delivery of the message' do
      expect { 2.times { described_class.call(payload) } }.to change(Whatsapp::Message, :count).by(1)
      expect(Copilot::AnswerMessageJob).to have_been_enqueued.with(Whatsapp::Message.last.id).once
    end

    context 'with a deactivated number' do
      let!(:inactive_instance) { create(:evolution_instance, :team, tenant:, mode_type: :copilot, activated_at: nil) }

      it 'stores the message without answering it' do
        expect(described_class.call(payload.merge('instanceId' => inactive_instance.id))).to be_persisted
        expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
      end
    end

    context 'with a number answered only by the team' do
      let!(:team_instance) { create(:evolution_instance, :team, tenant:) }

      it 'stores the message without answering it' do
        message = described_class.call(payload.merge('instanceId' => team_instance.id))

        expect(message).to have_attributes(evolution_instance: team_instance)
        expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
      end
    end

    it 'does not answer a hidden phone' do
      described_class.call(payload.merge('from' => '123@lid', 'phone' => nil))

      expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
    end

    it 'discards a message that did not come from the Evolution API, without storing or answering it' do
      [payload.except('provider'), payload.merge('provider' => 'other')].each do |unknown_payload|
        expect { described_class.call(unknown_payload) }.not_to change(Whatsapp::Message, :count)
      end

      expect(Copilot::AnswerMessageJob).not_to have_been_enqueued
    end

    it 'does not keep the message when the answer cannot be enqueued, so the job can store it again' do
      allow(Copilot::AnswerMessageJob).to receive(:perform_later).and_raise(ActiveJob::EnqueueError)

      expect { described_class.call(payload) }.to raise_error(ActiveJob::EnqueueError).and not_change(Whatsapp::Message, :count)
    end
  end

  it 'stores a media message without phone, text and timestamp' do
    freeze_time do
      message = described_class.call(payload.merge('from' => '123@lid', 'phone' => nil, 'type' => 'audioMessage', 'text' => nil, 'timestamp' => nil))

      expect(message).to have_attributes(sender: '123@lid', phone: nil, content_type: 'audioMessage', body: nil, sent_at: Time.current)
    end
  end
end
