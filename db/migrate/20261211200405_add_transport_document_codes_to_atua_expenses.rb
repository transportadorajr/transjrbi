class AddTransportDocumentCodesToAtuaExpenses < ActiveRecord::Migration[8.1]
  def up
    add_column :atua_expenses, :transport_document_codes, :bigint, array: true, default: [], null: false

    execute <<~SQL.squish
      UPDATE atua_expenses
      SET transport_document_codes = ARRAY[transport_document_code]
      WHERE transport_document_code IS NOT NULL
    SQL
  end

  def down
    remove_column :atua_expenses, :transport_document_codes
  end
end
