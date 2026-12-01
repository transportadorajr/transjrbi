module TimeCards
  class ImportCommand
    READ_ERRORS = [ArgumentError, IOError, TypeError, Roo::Error, Zip::Error, Ole::Storage::FormatError, Date::Error].freeze

    Result = Data.define(:imported, :errors)

    class << self
      def call(tenant, path, extension)
        new(tenant, path, extension).call
      end
    end

    def initialize(tenant, path, extension)
      @tenant = tenant
      @path = path
      @extension = extension
      @imported = []
      @errors = []
    end

    def call
      cards = ReadSecullumCommand.call(path, extension)
      return Result.new(imported:, errors: [I18n.t('time_cards.import.empty')]) if cards.empty?

      cards.each { |card| import(card) }
      Result.new(imported:, errors:)
    rescue *READ_ERRORS => e
      Result.new(imported: [], errors: [I18n.t('time_cards.import.unreadable', reason: e.message)])
    end

    private

    attr_reader :tenant, :path, :extension, :imported, :errors

    def import(card)
      employee = employee_for(card)
      return errors << I18n.t('time_cards.import.unknown_employee', name: card.name.presence || card.legal_id) if employee.nil?

      TimeCard.transaction { save(employee, card) }
      imported << employee
    end

    def save(employee, card)
      employee.time_cards.overlapping(card.start_on..card.end_on).delete_all
      time_card = employee.time_cards.create!(tenant:, start_on: card.start_on, end_on: card.end_on, **card.totals)

      card.days.select { |day| time_card.dates.cover?(day.date) }.each do |day|
        time_card.days.create!(tenant:, employee:, date: day.date, status_type: day.status_type, punches: day.punches,
                               manual_punches: day.manual_punches, **day.minutes)
      end
    end

    def employee_for(card)
      legal_id = card.legal_id.to_s.gsub(/\D/, '')
      employee = tenant.employees.find_by(legal_id:) if legal_id.present?
      employee || employee_by_registration(card)
    end

    def employee_by_registration(card)
      return if card.registration.blank?

      tenant.employees.where(registration: card.registration).find { |employee| same_name?(employee.name, card.name) }
    end

    def same_name?(name, other)
      normalize(name) == normalize(other)
    end

    def normalize(name)
      I18n.transliterate(name.to_s).squish.upcase
    end
  end
end
