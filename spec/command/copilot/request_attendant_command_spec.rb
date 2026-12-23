require 'rails_helper'

RSpec.describe Copilot::RequestAttendantCommand do
  let!(:tenant) { create(:tenant, trade_name: 'TransJR') }
  let!(:contact) { create(:copilot_contact, :driver, tenant:, name: 'João Silva', phone: '5511970000001') }
  let!(:conversation) { create(:copilot_conversation, contact:) }

  context 'with administrative contacts' do
    let!(:attendants) { [create(:copilot_contact, tenant:, phone: '5511970000002'), create(:copilot_contact, tenant:, phone: '5511970000003')] }

    before do
      create(:copilot_contact, tenant:, activated: false)
      create(:copilot_contact, :driver, tenant:)
      create(:copilot_contact)
    end

    it 'warns only the active administrative contacts of the tenant, through the Evolution API' do
      freeze_time do
        expect(described_class.call(contact, reason: " Dúvida sobre\na descarga ")).to eq(status: :requested)
        expect(conversation.reload.attendant_requested_at).to eq(Time.current)
      end

      text = "João Silva (Motorista) pediu para falar com um atendente.\nTelefone: +55 11 97000-0001\nMotivo: Dúvida sobre a descarga\n\n" \
             'Responda direto no número da pessoa. O que você escrever aqui vai para o Copiloto.'
      expect(Whatsapp::SendMessageJob).to have_been_enqueued.twice
      attendants.each do |attendant|
        expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(phone: "+#{attendant.phone}", text:, tenant_id: tenant.id, provider: 'evolution')
      end
    end

    it 'warns once an hour for each conversation' do
      described_class.call(contact)

      travel(59.minutes) { expect(described_class.call(contact)).to eq(status: :already_requested) }
      expect(Whatsapp::SendMessageJob).to have_been_enqueued.twice

      travel(61.minutes) { expect(described_class.call(contact)).to eq(status: :requested) }
      expect(Whatsapp::SendMessageJob).to have_been_enqueued.exactly(4).times
    end

    context 'when one of them is a dismissed employee' do
      let!(:employee) { create(:employee, tenant:) }

      before do
        attendants.first.update!(employee:)
        EmployeeDismissalForm.new(employee:, dismissed_on: Date.current, severance_paid_on: nil).save
      end

      it 'warns only the others' do
        expect(described_class.call(contact)).to eq(status: :requested)

        expect(Whatsapp::SendMessageJob).to have_been_enqueued.once
        expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(phone: '+5511970000003'))
      end
    end

    context 'when one of them asks' do
      let!(:attendant_conversation) { create(:copilot_conversation, contact: attendants.first) }

      it 'warns only the others' do
        described_class.call(attendants.first)

        expect(attendant_conversation.reload.attendant_requested_at).to be_present
        expect(Whatsapp::SendMessageJob).to have_been_enqueued.once
        expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(phone: '+5511970000003', text: include('Motivo: não informado')))
      end
    end

    context 'with another driver that asks in the same hour' do
      let!(:other_contact) { create(:copilot_contact, :driver, tenant:, name: 'Pedro Lima', phone: '5511970000004') }
      let!(:other_conversation) { create(:copilot_conversation, contact: other_contact) }

      it 'warns about each one apart, with only their own data' do
        described_class.call(contact, reason: 'Descarga')
        expect(other_conversation.reload.attendant_requested_at).to be_nil

        expect(described_class.call(other_contact)).to eq(status: :requested)

        text = a_string_including('Pedro Lima', '+55 11 97000-0004').and(satisfy { |body| ['João Silva', '97000-0001', 'Descarga'].none? { |data| body.include?(data) } })
        expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(text:)).twice
      end
    end

    context 'with a foreign phone' do
      before { contact.update!(phone: '+595981234567') }

      it 'shows it with its country code' do
        described_class.call(contact)

        expect(Whatsapp::SendMessageJob).to have_been_enqueued.with(hash_including(text: include('Telefone: +595981234567'))).twice
      end
    end
  end

  context 'when the only administrative contact is an inactive employee' do
    let!(:employee) { create(:employee, tenant:, activated: false) }

    before { create(:copilot_contact, tenant:, employee:) }

    it 'is unavailable and warns nobody' do
      expect(described_class.call(contact)).to eq(status: :unavailable)
      expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
    end
  end

  context 'without anyone to warn' do
    it 'reports it to the team and allows another request' do
      allow(Rails.error).to receive(:report)

      expect(described_class.call(contact)).to eq(status: :unavailable)

      expect(Rails.error).to have_received(:report)
        .with(an_instance_of(Copilot::AttendantUnavailableError).and(having_attributes(message: include('TransJR'))), severity: :error, context: { tenant_id: tenant.id })
      expect(conversation.reload.attendant_requested_at).to be_nil
      expect(Whatsapp::SendMessageJob).not_to have_been_enqueued
    end
  end
end
