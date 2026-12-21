require 'rails_helper'

RSpec.describe Atua::SchedulePreviousDayJob do
  let!(:enabled_tenant) { create(:tenant) }
  let!(:disabled_tenant) { create(:tenant) }

  let(:now) { Time.zone.local(2026, 10, 15, 0, 30) }

  around { |example| travel_to(now) { example.run } }

  context 'with the flag on for one tenant', flipper: { atua_import: :enabled_tenant } do
    it 'enqueues the movements of the previous day only for the enabled tenant' do
      described_class.perform_now

      %w[transport_documents manifests expenses toll_vouchers disagreed_transport_documents].each do |report_type|
        expect(Atua::ImportReportJob).to have_been_enqueued
          .with(enabled_tenant.id, report_type, Date.new(2026, 10, 14), Date.new(2026, 10, 14))
      end
      expect(Atua::ImportReportJob).to have_been_enqueued.exactly(5).times
      expect(Atua::ImportReportJob).not_to have_been_enqueued.with(disabled_tenant.id, any_args)
    end
  end

  context 'on a Saturday', flipper: :atua_import do
    let(:now) { Time.zone.local(2026, 10, 10, 0, 30) }

    it 'imports the expenses of the Friday' do
      described_class.perform_now

      expect(Atua::ImportReportJob).to have_been_enqueued
        .with(enabled_tenant.id, 'expenses', Date.new(2026, 10, 9), Date.new(2026, 10, 9))
    end
  end

  context 'on a Sunday', flipper: :atua_import do
    let(:now) { Time.zone.local(2026, 10, 11, 0, 30) }

    it 'does not import the expenses of the Saturday' do
      described_class.perform_now

      expect(Atua::ImportReportJob).to have_been_enqueued
        .with(enabled_tenant.id, 'transport_documents', Date.new(2026, 10, 10), Date.new(2026, 10, 10))
      expect(Atua::ImportReportJob).not_to have_been_enqueued.with(anything, 'expenses', any_args)
    end
  end

  context 'on a Monday', flipper: :atua_import do
    let(:now) { Time.zone.local(2026, 10, 12, 0, 30) }

    it 'does not import the expenses of the Sunday' do
      described_class.perform_now

      expect(Atua::ImportReportJob).to have_been_enqueued
        .with(enabled_tenant.id, 'manifests', Date.new(2026, 10, 11), Date.new(2026, 10, 11))
      expect(Atua::ImportReportJob).not_to have_been_enqueued.with(anything, 'expenses', any_args)
    end
  end

  context 'without the flag' do
    it 'enqueues nothing' do
      described_class.perform_now

      expect(Atua::ImportReportJob).not_to have_been_enqueued
    end
  end
end
