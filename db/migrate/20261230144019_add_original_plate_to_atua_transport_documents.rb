class AddOriginalPlateToAtuaTransportDocuments < ActiveRecord::Migration[8.1]
  def change
    add_column :atua_transport_documents, :original_plate, :string
  end
end
