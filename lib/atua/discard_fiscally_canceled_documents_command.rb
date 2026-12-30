module Atua
  class DiscardFiscallyCanceledDocumentsCommand < DiscardDisagreedDocumentsCommand
    private

    def documents
      tenant.atua_transport_documents.fiscally_canceled
    end
  end
end
