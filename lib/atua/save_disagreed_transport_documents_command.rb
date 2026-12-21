module Atua
  class SaveDisagreedTransportDocumentsCommand < SaveReportCommand
    MODEL = TransportDocument
    MAPPER = MapTransportDocumentsCommand

    def call
      codes = map_records.pluck(:code)
      scope = removal_scope
      return Result.new(inserted: 0, updated: 0, removed: 0, warning: warn(I18n.t('atua.warnings.missing_period'))) if scope.nil?

      updated = mark(scope, codes) + clear(scope, codes)
      DiscardDisagreedDocumentsCommand.call(tenant)

      Result.new(inserted: 0, updated:, removed: 0, warning: nil)
    end

    private

    def mark(scope, codes)
      scope.where(code: codes).not_disagreed.update_all(disagreed_at: imported_at, updated_at: imported_at)
    end

    def clear(scope, codes)
      scope.where.not(code: codes).disagreed.update_all(disagreed_at: nil, updated_at: imported_at)
    end
  end
end
