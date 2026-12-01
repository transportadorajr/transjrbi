module TimeCards
  class ReadSecullumCommand
    PERIOD = %r{(\d{2}/\d{2}/\d{4})\s+AT[ÉE]\s+(\d{2}/\d{2}/\d{4})}
    DATE = %r{\A(\d{2}/\d{2}/\d{4})}
    TIME = /\A(\d{1,3}):(\d{2})(\*?)\z/
    LABELS = { 'NOME:' => :name, 'CPF:' => :legal_id, 'Nº FOLHA:' => :registration }.freeze
    TOTAL_HEADERS = {
      'NORMAIS' => :normal_minutes, 'FALTAS' => :absence_minutes, 'EX50%' => :overtime_50_minutes,
      'EX100%' => :overtime_100_minutes, 'EXNOT' => :night_minutes
    }.freeze
    PUNCH_HEADER = /\A(ENTRADA|SA[ÍI]DA) \d+\z/
    MARKERS = { 'ATESTAD' => :medical_certificate, 'FALTA' => :absence, 'FOLGA' => :day_off, 'FERIADO' => :holiday }.freeze
    LABEL_LOOKAHEAD = 3

    Card = Data.define(:name, :legal_id, :registration, :start_on, :end_on, :days, :totals)
    Day = Data.define(:date, :status_type, :punches, :manual_punches, :minutes)

    class << self
      def call(path, extension)
        new(path, extension).call
      end
    end

    def initialize(path, extension)
      @path = path
      @extension = extension
      @cards = []
    end

    def call
      spreadsheet = Roo::Spreadsheet.open(path.to_s, extension: extension.delete('.').to_sym)
      spreadsheet.sheets.each { |name| read_sheet(spreadsheet.sheet(name)) }
      finish_card
      cards
    end

    private

    attr_reader :path, :extension, :cards, :card, :columns

    def read_sheet(sheet)
      return if sheet.last_row.nil?

      rows = (sheet.first_row..sheet.last_row).map { |line| sheet.row(line).map { |value| text(value) } }
      rows.each_with_index { |row, index| read_row(rows, row, index, sheet.first_column.to_i - 1) }
    end

    def read_row(rows, row, index, offset)
      period = row.lazy.filter_map { |value| value.upcase.match(PERIOD) }.first
      return start_card(period) if period

      read_labels(rows, row, index)
      first = row[offset].to_s.upcase
      return read_header(row) if first == 'DATA'
      return read_totals(row) if first == 'TOTAIS'

      read_day(row, first) if card && columns && first.match?(DATE)
    end

    def start_card(period)
      finish_card
      @card = { start_on: parse_date(period[1]), end_on: parse_date(period[2]), days: [] }
      @columns = nil
    end

    def finish_card
      return if card.nil? || card[:days].empty?

      cards << Card.new(name: card[:name], legal_id: card[:legal_id], registration: card[:registration], start_on: card[:start_on],
                        end_on: card[:end_on], days: card[:days], totals: card[:totals] || sum_days(card[:days]))
      @card = nil
    end

    def read_labels(rows, row, index)
      return if card.nil?

      row.each_with_index do |value, column|
        key = LABELS[value.upcase]
        card[key] = value_below(rows, index, column) if key
      end
    end

    def value_below(rows, index, column)
      rows[(index + 1)..(index + LABEL_LOOKAHEAD)].to_a.pluck(column).find(&:present?)
    end

    def read_header(row)
      @columns = { punches: [], totals: {} }
      row.each_with_index do |value, column|
        label = value.upcase
        columns[:punches] << column if label.match?(PUNCH_HEADER)
        columns[:totals][TOTAL_HEADERS[label]] = column if TOTAL_HEADERS.key?(label)
      end
    end

    def read_totals(row)
      return if card.nil? || columns.nil?

      card[:totals] = minutes_in(row)
    end

    def read_day(row, first)
      values = columns[:punches].map { |column| row[column] }.compact_blank
      punches = values.filter_map { |value| value.match(TIME) }
      minutes = minutes_in(row)

      card[:days] << Day.new(date: parse_date(first[DATE, 1]), status_type: status_for(values, punches, minutes),
                             punches: punches.map { |punch| punch_text(punch) },
                             manual_punches: punches.select { |punch| punch[3].present? }.map { |punch| punch_text(punch) },
                             minutes:)
    end

    def status_for(values, punches, minutes)
      markers = values.map(&:upcase)
      marker = MARKERS.find { |label, _| markers.any? { |value| value.start_with?(label) } }
      return marker.last if marker
      return :worked if punches.any?
      return :absence if minutes[:absence_minutes].positive?

      :unrecorded
    end

    def minutes_in(row)
      TOTAL_HEADERS.values.index_with { |key| columns[:totals][key] ? to_minutes(row[columns[:totals][key]]) : 0 }
    end

    def sum_days(days)
      TOTAL_HEADERS.values.index_with { |key| days.sum { |day| day.minutes[key] } }
    end

    def punch_text(punch)
      format('%<hours>02d:%<minutes>s', hours: punch[1].to_i, minutes: punch[2])
    end

    def to_minutes(value)
      match = value.to_s.match(TIME)
      match ? (match[1].to_i * 60) + match[2].to_i : 0
    end

    def text(value)
      case value
      when Date then value.strftime('%d/%m/%Y')
      when Numeric then numeric_text(value)
      else value.to_s.strip
      end
    end

    def numeric_text(value)
      return value.to_i.to_s if value >= 1 && value == value.to_i
      return value.to_s if value >= 1

      minutes = (value * 24 * 60).round
      format('%<hours>02d:%<minutes>02d', hours: minutes / 60, minutes: minutes % 60)
    end

    def parse_date(value)
      Date.strptime(value, '%d/%m/%Y')
    end
  end
end
