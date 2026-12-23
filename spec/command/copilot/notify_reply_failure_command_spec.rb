require 'rails_helper'

RSpec.describe Copilot::NotifyReplyFailureCommand do
  let(:error) { Whatsapp::RequestError.new('Recusado: {"exists":false,"number":"5511999999999"}') }

  before { allow(Rails.error).to receive(:report) }

  context 'with a reply whose second part failed' do
    let!(:message) { create(:whatsapp_message) }
    let!(:sent_part) { create(:whatsapp_message, :sent, tenant: message.tenant, delivery_id: 'job-1') }

    it 'tells the team what was lost, without the phone or the text' do
      described_class.call(message, "#{'a' * 400} #{'b' * 400}", delivery_id: 'job-1', error:)

      expect(Rails.error).to have_received(:report).with(
        an_instance_of(Copilot::ReplyFailedError).and(
          have_attributes(
            message: "A resposta do Copiloto à mensagem #{message.id} da empresa #{message.tenant.trade_name} não foi entregue. " \
                     'Falhou a parte 2 de 2: Recusado: {"exists":false,"number":"[FILTERED]"}',
          ),
        ),
        severity: :error, context: { tenant_id: message.tenant_id }, source: 'copilot.reply',
      ).once
    end
  end

  it 'reports the original error when the message was removed' do
    described_class.call(nil, 'Oi!', delivery_id: 'job-1', error:)

    expect(Rails.error).to have_received(:report).with(error, severity: :error).once
  end
end
