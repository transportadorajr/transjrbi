module TransportDocuments
  class RecordFiscalCancellationCommand
    class << self
      def call(transport_document, canceled_on:, note:, user:)
        new(transport_document, canceled_on:, note:, user:).call
      end
    end

    def initialize(transport_document, canceled_on:, note:, user:)
      @transport_document = transport_document
      @canceled_on = canceled_on
      @note = note
      @user = user
    end

    def call
      transport_document.with_lock do
        next if transport_document.fiscally_canceled?

        transport_document.update!(
          fiscally_canceled_at: canceled_on.beginning_of_day, fiscal_cancellation_note: note.presence,
          fiscal_cancellation_recorded_at: Time.current, fiscal_cancellation_recorded_by: user
        )
        Atua::DiscardFiscallyCanceledDocumentsCommand.call(transport_document.tenant)
        FreightExpenses::CalculateJob.perform_later(transport_document.tenant_id)
      end

      transport_document.reload
    end

    private

    attr_reader :transport_document, :canceled_on, :note, :user
  end
end
