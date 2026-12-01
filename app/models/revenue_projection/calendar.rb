module RevenueProjection
  class Calendar
    MONTH_END_DAYS = 3
    YEAR_END_BREAK_START_DAY = 20
    YEAR_END_BREAK_FINISH_DAY = 6

    def initialize(holidays)
      @holidays = holidays
    end

    def day_type(date)
      holiday = holidays[date]
      return holiday_day_type(holiday) if holiday && !date.sunday?
      return :year_end_break if year_end_break?(date)

      month_end?(date) ? :month_end : :regular
    end

    def year_end_break?(date)
      return false if date.sunday?

      (date.month == 12 && date.day >= YEAR_END_BREAK_START_DAY) || (date.month == 1 && date.day <= YEAR_END_BREAK_FINISH_DAY)
    end

    def month_end?(date)
      !date.sunday? && month_end_dates(date.year, date.month).include?(date)
    end

    private

    attr_reader :holidays

    def holiday_day_type(holiday)
      return :bridge_day if holiday.bridge_day?
      return :optional_day if holiday.optional?

      holiday.date.saturday? ? :saturday_holiday : :weekday_holiday
    end

    def month_end_dates(year, month)
      @month_end_dates ||= {}
      @month_end_dates[[year, month]] ||= Date.new(year, month, -1).downto(Date.new(year, month, 1)).reject(&:sunday?).first(MONTH_END_DAYS)
    end
  end
end
