class AddDisagreedAtToAtuaTransportDocuments < ActiveRecord::Migration[8.1]
  def change
    add_column :atua_transport_documents, :disagreed_at, :datetime
  end
end
