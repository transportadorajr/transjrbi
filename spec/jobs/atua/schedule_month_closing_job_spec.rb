require 'rails_helper'

RSpec.describe Atua::ScheduleMonthClosingJob do
  let!(:enabled_tenant) { create(:tenant) }
  let!(:disabled_tenant) { create(:tenant) }

  around { |example| travel_to(Time.zone.local(2026, 11, 3, 4)) { example.run } }

  context 'with the flag on for one tenant', flipper: { atua_import: :enabled_tenant } do
    it 'enqueues the whole previous month of movements only for the enabled tenant' do
      described_class.perform_now

      %w[transport_documents manifests expenses toll_vouchers disagreed_transport_documents].each do |report_type|
        expect(Atua::ImportReportJob).to have_been_enqueued
          .with(enabled_tenant.id, report_type, Date.new(2026, 10, 1), Date.new(2026, 10, 31))
      end
      expect(Atua::ImportReportJob).to have_been_enqueued.exactly(5).times
    end
  end

  context 'without the flag' do
    it 'enqueues nothing' do
      described_class.perform_now

      expect(Atua::ImportReportJob).not_to have_been_enqueued
    end
  end
end
