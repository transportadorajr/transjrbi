class AddDisagreedTransportDocumentsToAtuaImportReportType < ActiveRecord::Migration[8.1]
  def change
    add_enum_value :atua_import_report_type, 'disagreed_transport_documents'
  end
end
