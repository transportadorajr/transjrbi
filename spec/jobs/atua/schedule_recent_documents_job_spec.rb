require 'rails_helper'

RSpec.describe Atua::ScheduleRecentDocumentsJob do
  let!(:enabled_tenant) { create(:tenant) }
  let!(:disabled_tenant) { create(:tenant) }

  around { |example| travel_to(Time.zone.local(2026, 12, 21, 4, 30)) { example.run } }

  context 'with the flag on for one tenant', flipper: { atua_import: :enabled_tenant } do
    it 'enqueues the transport documents and the disagreed ones of the last 30 days only for the enabled tenant' do
      described_class.perform_now

      %w[transport_documents disagreed_transport_documents].each do |report_type|
        expect(Atua::ImportReportJob).to have_been_enqueued
          .with(enabled_tenant.id, report_type, Date.new(2026, 11, 21), Date.new(2026, 12, 20))
      end
      expect(Atua::ImportReportJob).to have_been_enqueued.exactly(2).times
    end
  end

  it 'runs every day at 4h30' do
    expect(GoodJob.configuration.cron.fetch(:atua_recent_documents).slice(:cron, :class))
      .to eq(cron: '30 4 * * * America/Sao_Paulo', class: 'Atua::ScheduleRecentDocumentsJob')
  end

  context 'without the flag' do
    it 'enqueues nothing' do
      described_class.perform_now

      expect(Atua::ImportReportJob).not_to have_been_enqueued
    end
  end
end
