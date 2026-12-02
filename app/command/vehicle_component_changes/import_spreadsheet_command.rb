module VehicleComponentChanges
  class ImportSpreadsheetCommand
    SHEET = 'PLACAS'.freeze
    HEADERS = { plate: 'PLACA', odometer_km: 'KM NA TROCA', changed_on: 'DATA TROCA', next_change_km: 'PRÓXIMA TROCA' }.freeze

    class << self
      def call(tenant, path)
        new(tenant, path).call
      end
    end

    def initialize(tenant, path)
      @tenant = tenant
      @path = path
    end

    def call
      ImportCommand.call(tenant, rows)
    end

    private

    attr_reader :tenant, :path

    def rows
      workbook = Roo::Excelx.new(path.to_s)
      sheet = workbook.sheet(workbook.sheets.include?(SHEET) ? SHEET : 0)
      columns = HEADERS.transform_values { |header| sheet.row(sheet.first_row).map { |cell| cell.to_s.strip.upcase }.index(header) }

      ((sheet.first_row + 1)..sheet.last_row.to_i).map do |line|
        values = sheet.row(line)
        columns.transform_values { |index| values[index] }
      end
    end
  end
end
