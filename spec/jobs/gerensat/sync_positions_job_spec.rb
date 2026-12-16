require 'rails_helper'

RSpec.describe Gerensat::SyncPositionsJob do
  it 'stores the positions' do
    allow(Gerensat::SyncPositionsCommand).to receive(:call)

    described_class.perform_now

    expect(Gerensat::SyncPositionsCommand).to have_received(:call)
  end

  it 'reports the API error and waits for the next run instead of retrying' do
    error = Gerensat::RequestError.new('Gerensat indisponível', status: 503)
    allow(Gerensat::SyncPositionsCommand).to receive(:call).and_raise(error)
    allow(Rails.error).to receive(:report)

    expect { described_class.perform_now }.not_to have_enqueued_job(described_class)
    expect(Rails.error).to have_received(:report).with(error)
  end

  it 'is scheduled every 15 minutes' do
    expect(GoodJob.configuration.cron.fetch(:gerensat_positions).slice(:cron, :class))
      .to eq(cron: '*/15 * * * * America/Sao_Paulo', class: 'Gerensat::SyncPositionsJob')
  end
end
