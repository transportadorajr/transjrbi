module TransportDocuments
  class RevertFiscalCancellationCommand
    CLEARED_ATTRIBUTES = {
      fiscally_canceled_at: nil, fiscal_cancellation_note: nil, fiscal_cancellation_recorded_at: nil, fiscal_cancellation_recorded_by: nil
    }.freeze

    class << self
      def call(transport_document)
        new(transport_document).call
      end
    end

    def initialize(transport_document)
      @transport_document = transport_document
    end

    def call
      transport_document.with_lock do
        next unless transport_document.fiscally_canceled?

        restore unless transport_document.disagreed?
        transport_document.update!(CLEARED_ATTRIBUTES)
        Atua::LinkExpensesCommand.call(transport_document.tenant)
        FreightExpenses::CalculateJob.perform_later(transport_document.tenant_id)
      end

      transport_document
    end

    private

    attr_reader :transport_document

    def restore
      transport_document.transport_document_manifests.where(removed_from_atua_at: transport_document.removed_from_atua_at)
        .update_all(removed_from_atua_at: nil, updated_at: Time.current)
      transport_document.update!(removed_from_atua_at: nil)
    end
  end
end
