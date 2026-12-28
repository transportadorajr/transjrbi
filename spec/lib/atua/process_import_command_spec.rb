require 'rails_helper'

RSpec.describe Atua::ProcessImportCommand do
  let(:tenant) { create(:tenant) }
  let(:import) { create(:atua_import, tenant:, report_type: 'manifests', status_type: 'running', started_at: Time.current) }

  before { import.file.attach(io: atua_fixture_path(:manifests).open, filename: 'manifests.xls') }

  it 'saves the records of the attached file and finishes the import' do
    described_class.call(import)

    expect(import.reload).to have_attributes(status_type: 'succeeded', rows_read: 390, inserted_count: 217, updated_count: 0)
    expect(tenant.atua_manifests.count).to eq(217)
  end

  it 'deletes the file once the import succeeds' do
    described_class.call(import)

    expect(import.reload.file).not_to be_attached
    expect(ActiveStorage::Blob.count).to eq(0)
  end

  context 'without a file because the Atua had no records' do
    let!(:empty_import) { create(:atua_import, tenant:, report_type: 'manifests', status_type: 'running', started_at: Time.current) }

    it 'finishes the import without rows when it is told that the report is empty' do
      described_class.call(empty_import, empty: true)

      expect(empty_import.reload).to have_attributes(status_type: 'succeeded', rows_read: 0, inserted_count: 0, error_message: nil)
    end

    it 'fails the import when it is not told that the report is empty' do
      described_class.call(empty_import)

      expect(empty_import.reload).to have_attributes(status_type: 'failed', rows_read: 0)
    end
  end

  it 'calculates the empty legs from the start of the imported period' do
    expect { described_class.call(import) }.to have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-01')
  end

  it 'does not link the expenses after importing manifests' do
    expect { described_class.call(import) }.not_to have_enqueued_job(Atua::LinkExpensesJob)
  end

  %w[expenses transport_documents vehicles].each do |report_type|
    context "when importing #{report_type}" do
      let(:import) { create(:atua_import, tenant:, report_type:, status_type: 'running', started_at: Time.current) }

      before { import.file.attach(io: atua_fixture_path(report_type).open, filename: "#{report_type}.xls") }

      it 'links the expenses of the tenant to their freights and vehicles' do
        expect { described_class.call(import) }.to have_enqueued_job(Atua::LinkExpensesJob).with(tenant.id)
      end
    end
  end

  %w[expenses vehicles].each do |report_type|
    context "when importing #{report_type} for the component changes" do
      let(:import) { create(:atua_import, tenant:, report_type:, status_type: 'running', started_at: Time.current) }

      before { import.file.attach(io: atua_fixture_path(report_type).open, filename: "#{report_type}.xls") }

      it 'saves the oil and battery changes of the expenses' do
        expect { described_class.call(import) }.to have_enqueued_job(Atua::SaveComponentChangesJob).with(tenant.id)
      end
    end
  end

  it 'does not save the component changes after importing manifests' do
    expect { described_class.call(import) }.not_to have_enqueued_job(Atua::SaveComponentChangesJob)
  end

  it 'does not link the value complements after importing manifests' do
    allow(Atua::LinkComplementsCommand).to receive(:call)

    described_class.call(import)

    expect(Atua::LinkComplementsCommand).not_to have_received(:call)
  end

  context 'when importing transport_documents' do
    let(:import) { create(:atua_import, tenant:, report_type: 'transport_documents', status_type: 'running', started_at: Time.current) }

    before { import.file.attach(io: atua_fixture_path(:transport_documents).open, filename: 'transport_documents.xls') }

    it 'links the value complements of the tenant to the transport documents they complement' do
      allow(Atua::LinkComplementsCommand).to receive(:call)

      described_class.call(import)

      expect(Atua::LinkComplementsCommand).to have_received(:call).with(tenant)
    end

    it 'imports the vehicles to pull the registry of the drivers missing from it', flipper: :atua_import do
      expect { described_class.call(import) }.to have_enqueued_job(Atua::ImportReportJob).with(tenant.id, 'vehicles')
    end
  end

  it 'does not import the vehicles after importing manifests', flipper: :atua_import do
    expect { described_class.call(import) }.not_to have_enqueued_job(Atua::ImportReportJob)
  end

  it 'recalculates the freight expenses after importing manifests' do
    expect { described_class.call(import) }.to have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)
  end

  %w[customers transport_documents].each do |report_type|
    context "when importing #{report_type}" do
      let(:import) { create(:atua_import, tenant:, report_type:, status_type: 'running', started_at: Time.current) }

      before { import.file.attach(io: atua_fixture_path(report_type).open, filename: "#{report_type}.xls") }

      it 'calculates the commissions of the tenant' do
        expect { described_class.call(import) }.to have_enqueued_job(FreightExpenses::CalculateJob).with(tenant.id)
      end
    end
  end

  context 'when saving the expenses fails' do
    let(:import) { create(:atua_import, tenant:, report_type: 'expenses', status_type: 'running', started_at: Time.current) }

    before do
      import.file.attach(io: atua_fixture_path(:expenses).open, filename: 'expenses.xls')
      allow(Atua::Expense).to receive(:upsert_all).and_raise(ActiveRecord::StatementInvalid, 'PG::Error: connection lost')
    end

    it 'does not link the expenses' do
      expect { described_class.call(import) }.not_to have_enqueued_job(Atua::LinkExpensesJob)

      expect(import.reload.status_type).to eq('failed')
    end
  end

  context 'when saving fails halfway' do
    before do
      allow(Atua::ManifestDocument).to receive(:insert_all).and_raise(ActiveRecord::StatementInvalid, 'PG::Error: connection lost')
    end

    it 'rolls back everything saved from the file and records the failure' do
      described_class.call(import)

      expect(import.reload).to have_attributes(status_type: 'failed', error_message: 'PG::Error: connection lost', inserted_count: 0)
      expect(tenant.atua_manifests.count).to eq(0)
      expect(tenant.atua_manifest_documents.count).to eq(0)
    end

    it 'records the failure and raises the error when asked to' do
      expect { described_class.call(import, raise_errors: true) }
        .to raise_error(ActiveRecord::StatementInvalid, 'PG::Error: connection lost')

      expect(import.reload).to have_attributes(status_type: 'failed', error_type: 'unexpected')
    end

    it 'keeps the file to reprocess it later' do
      described_class.call(import)

      expect(import.reload.file).to be_attached
      expect(ActiveStorage::Blob.count).to eq(1)
    end

    it 'does not calculate the empty legs' do
      expect { described_class.call(import) }.not_to have_enqueued_job(EmptyLegs::CalculateJob)
    end
  end
end
