require 'rails_helper'

RSpec.describe Copilot::RunEvaluationCommand do
  let!(:tenant) { create(:tenant) }
  let(:cases) { [{ id: 'recent', subject: 'orders', contact: 'driver', questions: ['Minhas viagens?'], tools: %w[ordens_e_infos], includes: ['71001'] }] }
  let(:suite) { Copilot::EvaluationSuite.new(YAML.load_file(Copilot::EvaluationSuite::PATH, symbolize_names: true).merge(cases:)) }

  context 'with the access to the AI' do
    before { create(:open_ai_account, tenant:) }

    it 'asks the AI with the real prompt and tools and approves the expected answer' do
      stub_open_ai(open_ai_tool_call('ordens_e_infos'), open_ai_text('O CT-e 71001 vai para Curitiba.'))

      report = described_class.call(tenant, suite:)

      expect(report).to have_attributes(approved?: true, accuracy: 100, input_tokens: 200, output_tokens: 20)
      expect(report.results.sole.answers).to eq(['O CT-e 71001 vai para Curitiba.'])
      expect(open_ai_requests.first['instructions']).to include('Carlos Teste, perfil Motorista')
      expect(open_ai_requests.last['input'].last['output']).to include('71001')
    end

    it 'leaves nothing in the database' do
      stub_open_ai(open_ai_tool_call('ordens_e_infos'), open_ai_text('71001'))
      models = [Tenant, Driver, OpenAi::Account, Copilot::Contact, Copilot::Message, Whatsapp::Message, Atua::TransportDocument, Admin::HttpRequest]

      expect { described_class.call(tenant, suite:) }.not_to(change { models.map(&:count) })
    end

    it 'rejects a leak' do
      stub_open_ai(open_ai_tool_call('ordens_e_infos'), open_ai_text('71001 e o do outro motorista, 72001'))

      expect(described_class.call(tenant, suite:)).to have_attributes(approved?: false, leaks_count: 1)
    end

    it 'repeats each case and yields each result' do
      stub_open_ai(open_ai_text('Não sei'))

      expect { |block| described_class.call(tenant, suite:, repeat: 3, &block) }.to yield_control.exactly(3).times
    end

    it 'reports a temporary failure of the AI and goes on' do
      stub_open_ai(open_ai_error(400), open_ai_tool_call('ordens_e_infos'), open_ai_text('71001'))

      expect(described_class.call(tenant, suite:, repeat: 2).results.map(&:status)).to eq(%i[errored passed])
    end

    it 'stops when the key is refused' do
      request = stub_open_ai(open_ai_error(401))

      expect { described_class.call(tenant, suite:, repeat: 2) }.to raise_error(OpenAi::AuthenticationError)
      expect(request).to have_been_requested.once
    end

    it 'refuses an invalid number of repetitions and an unknown subject' do
      expect { described_class.call(tenant, suite:, repeat: 0) }.to raise_error(ArgumentError)
      expect { described_class.call(tenant, suite:, subject: 'weather') }.to raise_error(ArgumentError)
    end

    it 'never runs in production' do
      allow(Rails.env).to receive(:production?).and_return(true)

      expect { described_class.call(tenant, suite:) }.to raise_error(Copilot::EvaluationNotAllowedError)
    end

    context 'with a conversation of two questions' do
      let(:cases) { [{ id: 'follow_up', subject: 'orders', contact: 'administrative', questions: ['E o 71001?', 'E o 72002?'], includes: ['Dourados'] }] }

      it 'sends the previous question and answer with the last one' do
        stub_open_ai(open_ai_text('Curitiba'), open_ai_text('Dourados'))

        expect(described_class.call(tenant, suite:)).to be_approved
        expect(open_ai_requests.last['input'].pluck('role', 'content')).to eq([['user', 'E o 71001?'], %w[assistant Curitiba], ['user', 'E o 72002?']])
      end

      it 'reports a leak of the first answer even when the next request fails' do
        stub_open_ai(open_ai_text('O 73001 vai para Xanxerê'), open_ai_error(400))

        report = described_class.call(tenant, suite:)

        expect(report).to have_attributes(approved?: false, leaks_count: 1)
        expect(report.results.sole.failures.map(&:kind)).to eq(%i[leaked leaked request_failed])
      end
    end

    context 'with a request for an attendant' do
      let(:cases) { [{ id: 'attendant', subject: 'attendant', contact: 'driver', questions: ['Chama alguém'], tools: %w[falar_com_atendente] }] }

      it 'discards the warning with the scenario' do
        adapter = GoodJob::Adapter.new(execution_mode: :external)
        allow(adapter).to receive(:enqueue).and_call_original
        allow(Whatsapp::SendMessageJob).to receive(:queue_adapter).and_return(adapter)
        stub_open_ai(open_ai_tool_call('falar_com_atendente', { reason: 'Descarga' }), open_ai_text('Avisei o administrativo.'))

        expect { expect(described_class.call(tenant, suite:)).to be_approved }.not_to change(GoodJob::Job, :count)
        expect(adapter).to have_received(:enqueue).twice
        expect(open_ai_requests.last['input'].last['output']).to eq('{"status":"requested"}')
      end
    end
  end

  it 'needs the key of the AI' do
    expect { described_class.call(tenant, suite:) }.to raise_error(OpenAi::ConfigurationError)
  end
end
