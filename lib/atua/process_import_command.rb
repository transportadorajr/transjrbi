module Atua
  class ProcessImportCommand
    EMPTY_LEG_REPORTS = %w[manifests transport_documents disagreed_transport_documents].freeze
    EXPENSE_LINK_REPORTS = %w[expenses transport_documents vehicles].freeze
    COMMISSION_REPORTS = %w[customers manifests transport_documents].freeze
    COMPLEMENT_LINK_REPORT = 'transport_documents'.freeze
    COMPONENT_CHANGE_REPORTS = %w[expenses vehicles].freeze

    class << self
      def call(import, empty: false, raise_errors: false)
        new(import, empty:, raise_errors:).call
      end
    end

    def initialize(import, empty: false, raise_errors: false)
      @import = import
      @empty = empty
      @raise_errors = raise_errors
    end

    def call
      spreadsheet = empty ? empty_spreadsheet : read_spreadsheet
      result = ActiveRecord::Base.transaction { SaveReportCommand.for(import.report_type).call(import, spreadsheet) }

      import.succeed!(
        rows_read: spreadsheet.rows.size, inserted_count: result.inserted, updated_count: result.updated,
        removed_count: result.removed, warning_message: result.warning
      )
      import.file.purge
      calculate_empty_legs
      link_complements
      link_expenses
      save_component_changes
      calculate_commissions
      ImportNewDriversCommand.call(import)
      import
    rescue StandardError => e
      FailImportCommand.call(import, e)
      raise if raise_errors

      import
    end

    private

    attr_reader :import, :empty, :raise_errors

    def calculate_empty_legs
      return unless EMPTY_LEG_REPORTS.include?(import.report_type)

      EmptyLegs::ScheduleCalculationCommand.call(import.tenant_id, import.start_date&.iso8601)
    end

    def link_complements
      return unless import.report_type == COMPLEMENT_LINK_REPORT

      LinkComplementsCommand.call(import.tenant)
    end

    def link_expenses
      return unless EXPENSE_LINK_REPORTS.include?(import.report_type)

      LinkExpensesJob.perform_later(import.tenant_id)
    end

    def save_component_changes
      return unless COMPONENT_CHANGE_REPORTS.include?(import.report_type)

      SaveComponentChangesJob.perform_later(import.tenant_id)
    end

    def calculate_commissions
      return unless COMMISSION_REPORTS.include?(import.report_type)

      FreightExpenses::CalculateJob.perform_later(import.tenant_id)
    end

    def empty_spreadsheet
      ReadSpreadsheetCommand::Result.new(headers: SaveReportCommand.for(import.report_type)::MAPPER::REQUIRED_COLUMNS, rows: [])
    end

    def read_spreadsheet
      raise Error, I18n.t('atua.errors.missing_file', id: import.id) unless import.file.attached?

      import.file.open { |file| ReadSpreadsheetCommand.call(import.tenant, file.path) }
    end
  end
end
