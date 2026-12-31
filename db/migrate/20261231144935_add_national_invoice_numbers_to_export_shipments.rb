class AddNationalInvoiceNumbersToExportShipments < ActiveRecord::Migration[8.1]
  def change
    add_column :export_shipments, :national_invoice_numbers, :string, array: true, default: [], null: false
  end
end
