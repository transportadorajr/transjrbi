class AddFiscalCancellationToAtuaTransportDocuments < ActiveRecord::Migration[8.1]
  def change
    add_column :atua_transport_documents, :fiscally_canceled_at, :datetime
    add_column :atua_transport_documents, :fiscal_cancellation_note, :string
    add_column :atua_transport_documents, :fiscal_cancellation_recorded_at, :datetime
    add_reference :atua_transport_documents, :fiscal_cancellation_recorded_by, foreign_key: { to_table: :users }
  end
end
