require 'rails_helper'

RSpec.describe Dashboard::Copilot do
  subject(:dashboard) { described_class.new(tenant.copilot_messages, period:, account:) }

  let(:tenant) { create(:tenant) }
  let(:conversation) { create(:copilot_conversation, contact: create(:copilot_contact, tenant:)) }
  let(:period) { Date.new(2026, 12, 1)..Date.new(2026, 12, 31) }
  let(:account) { nil }

  before { travel_to Time.zone.local(2026, 12, 4, 10) }

  def create_message(*tools_used, on: 1, **)
    create(:copilot_message, conversation:, created_at: Time.zone.local(2026, 12, on, 9), tools_used:, **)
  end

  def tool(name, status, **arguments)
    { name:, status:, arguments: }
  end

  def faq(question, status = 'ok')
    tool('duvidas_frequentes', status, question:)
  end

  context 'without messages' do
    it 'has nothing to show' do
      expect(dashboard).to have_attributes(messages_count: 0, errors_count: 0, total_tokens: 0, not_found_rate: nil, subjects_data: {}, questions: [])
    end
  end

  context 'with messages in the period' do
    before do
      create_message(on: 1, input_tokens: 1_000, output_tokens: 200)
      create_message(on: 3, input_tokens: 500, output_tokens: 100, error_message: 'Falhou')
      create_message(on: 3)
      create(:copilot_message, conversation:, created_at: Time.zone.local(2026, 11, 30, 23), input_tokens: 9_999)
      create(:copilot_message, created_at: Time.zone.local(2026, 12, 1, 9), input_tokens: 9_999)
    end

    it 'counts the messages, errors and tokens of the period' do
      expect(dashboard).to have_attributes(messages_count: 3, errors_count: 1, input_tokens: 1_500, output_tokens: 300, total_tokens: 1_800)
    end

    it 'lists every day up to today, even the ones without messages' do
      expect(dashboard.daily_data).to eq(Date.new(2026, 12, 1) => 1, Date.new(2026, 12, 2) => 0, Date.new(2026, 12, 3) => 2, Date.new(2026, 12, 4) => 0)
    end
  end

  describe '#cost' do
    before { create_message(input_tokens: 2_000_000, output_tokens: 500_000) }

    it 'is unknown without an account or its prices' do
      expect(dashboard.cost).to be_nil
      expect(described_class.new(tenant.copilot_messages, period:, account: build(:open_ai_account)).cost).to be_nil
    end

    context 'with the token prices' do
      let(:account) { build(:open_ai_account, tenant:, input_token_price_cents: 25, output_token_price_cents: 200) }

      it 'applies the price of a million tokens to each kind' do
        expect(dashboard.cost).to eq(Money.from_cents(150, 'USD'))
      end
    end
  end

  describe '#not_found_rate' do
    it 'considers only the messages with a conclusive lookup' do
      create_message(tool('ordens_e_infos', 'ok'))
      create_message(tool('agenda_manutencao', 'not_found'))
      create_message(faq('ferias', 'not_found'), faq('folga'))
      create_message(tool('ordens_e_infos', 'not_found'), tool('ordens_e_infos', 'not_found'))
      create_message(tool('ordens_e_infos', 'missing_filter'))
      create_message(tool('falar_com_atendente', 'requested'))
      create_message

      expect(dashboard.not_found_rate).to eq(50)
    end
  end

  describe '#subjects_data' do
    it 'counts each message once for each subject, from the most consulted' do
      create_message(faq('folga'), faq('ferias'))
      create_message(tool('ordens_e_infos', 'ok'), tool('falar_com_atendente', 'requested'))
      create_message(tool('ordens_e_infos', 'missing_filter'))
      create_message(tool('inexistente', 'unknown_tool'))

      expect(dashboard.subjects_data.to_a).to eq([['ordens_e_infos', 2], ['duvidas_frequentes', 1], ['falar_com_atendente', 1]])
    end

    it 'covers every tool of the Copiloto' do
      expect(described_class::SUBJECTS).to match_array(Copilot::ExecuteToolCommand::TOOLS.keys)
    end
  end

  describe '#questions' do
    it 'groups the same question whatever the case, accents and punctuation' do
      create_message(faq('Férias'))
      create_message(faq('ferias?', 'not_found'))
      create_message(faq('comprovante', 'not_found'))

      expect(dashboard.questions.map(&:to_h)).to eq([{ text: 'Férias', count: 2, not_found_count: 1 }, { text: 'comprovante', count: 1, not_found_count: 1 }])
    end

    it 'counts a question repeated in the same message once, as answered when any search found it' do
      create_message(faq('folga', 'not_found'), faq('folga'))

      expect(dashboard.questions.map(&:to_h)).to eq([{ text: 'folga', count: 1, not_found_count: 0 }])
    end

    it 'sorts by the question ignoring accents and by the counts, keeping the most common first by default' do
      create_message(faq('férias', 'not_found'))
      create_message(faq('Zona azul'))
      create_message(faq('zona azul'))
      create_message(faq('folga'))

      texts = ->(*sort) { dashboard.sorted_questions(*sort).map(&:text) }

      expect(texts.call('question', 'asc')).to eq(['férias', 'folga', 'Zona azul'])
      expect(texts.call('question', 'desc')).to eq(['Zona azul', 'folga', 'férias'])
      expect(texts.call('count', 'desc').first).to eq('Zona azul')
      expect(texts.call('not_found_count', 'desc').first).to eq('férias')
      expect(texts.call('unknown', 'desc')).to eq(['Zona azul', 'férias', 'folga'])
    end

    it 'ignores the searches without a question' do
      create_message(tool('duvidas_frequentes', 'missing_filter', question: nil))
      create_message(faq('?', 'not_found'))

      expect(dashboard.questions).to be_empty
    end
  end
end
