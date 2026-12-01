module TimeCardsHelper
  DAY_STATUS_KINDS = {
    worked: :success, absence: :danger, day_off: :info, holiday: :secondary, medical_certificate: :warning, unrecorded: :light
  }.freeze

  def time_cards_menu(time_card)
    menus = []

    menus << time_card_show_menu(time_card) if can?(:read, :time_cards)

    menus
  end

  def time_card_hours(minutes)
    format('%<hours>02d:%<minutes>02d', hours: minutes / 60, minutes: minutes % 60)
  end

  def time_card_day_hours(minutes)
    minutes.positive? ? time_card_hours(minutes) : '-'
  end

  def time_card_period_text(time_card)
    t('time_cards.period', start: l(time_card.start_on), finish: l(time_card.end_on))
  end

  def time_card_month_text(month)
    l(Vacation.month_dates(month).first, format: :month_name)
  end

  def time_card_month_path(time_card)
    time_cards_path(month: time_card.start_on.strftime('%Y-%m'))
  end

  def time_card_day_date(day)
    l(day.date, format: :week_day)
  end

  def time_card_day_status_badge(day)
    status_badge(day.status_type_name, kind: DAY_STATUS_KINDS.fetch(day.status_type.to_sym))
  end

  def time_card_day_punches(day)
    return '-' if day.punches.empty?

    safe_join(day.punches.each_slice(2).map { |pair| time_card_punch_pair(day, pair) }, ' ')
  end

  def time_card_day_punches_text(day)
    day.punches.map { |punch| day.manual_punch?(punch) ? "#{punch}*" : punch }.join(' ')
  end

  def time_card_company_type_options
    options_for_select(Employee.enum_options_for_select(:company_type), params[:company_type])
  end

  def time_card_import_button
    return unless can?(:create, :time_cards)

    link_to '#timeCardImportModal', class: 'btn btn-primary btn-primary-action btn-round', data: { bs_toggle: :modal } do
      concat icon(:'file-earmark-spreadsheet', class: 'me-2')
      concat t('time_cards.index.import')
    end
  end

  def time_card_total_header(total, css_class = nil)
    sortable_header(TimeCard.human_attribute_name(total), total, first_direction: :desc, class: [css_class, 'text-end'].compact.join(' '))
  end

  def time_card_total_columns
    TimeCard::TOTALS.map { |total| [TimeCard.human_attribute_name(total), total, :desc] }
  end

  def time_cards_xlsx_sheets(time_cards)
    columns = [xlsx_field(TimeCard.human_attribute_name(:employee)) { |time_card| time_card.employee.name },
               xlsx_field(Employee.human_attribute_name(:company_type)) { |time_card| time_card.employee.company_type_name },
               xlsx_field(TimeCard.human_attribute_name(:start_on), :date, &:start_on),
               xlsx_field(TimeCard.human_attribute_name(:end_on), :date, &:end_on),
               *time_card_total_xlsx_fields]

    [Export::Sheet.new(name: t('time_cards.index.title'), columns:, rows: time_cards)]
  end

  def time_card_days_xlsx_sheets(time_card, days)
    columns = [xlsx_field(TimeCardDay.human_attribute_name(:date), :date, &:date),
               xlsx_field(TimeCardDay.human_attribute_name(:status_type), &:status_type_name),
               xlsx_field(TimeCardDay.human_attribute_name(:punches)) { |day| time_card_day_punches_text(day) },
               *time_card_total_xlsx_fields]

    [Export::Sheet.new(name: time_card.employee.name.truncate(31, omission: ''), columns:, rows: days)]
  end

  def time_cards_pdf_report(time_cards, month)
    PdfReport.new(
      title: t('time_cards.index.pdf.header'),
      subtitle: time_card_month_text(month),
      columns: [pdf_column(TimeCard.human_attribute_name(:employee), '2fr'), pdf_column(TimeCard.human_attribute_name(:start_on)),
                *time_card_total_pdf_columns],
      rows: time_cards.map do |time_card|
        [time_card.employee.name, time_card_period_text(time_card), *TimeCard::TOTALS.map { |total| time_card_hours(time_card.public_send(total)) }]
      end,
    )
  end

  def time_card_days_pdf_report(time_card, days)
    PdfReport.new(
      title: t('time_cards.show.pdf.header', name: time_card.employee.name),
      subtitle: time_card_period_text(time_card),
      columns: [pdf_column(TimeCardDay.human_attribute_name(:date)), pdf_column(TimeCardDay.human_attribute_name(:status_type)),
                pdf_column(TimeCardDay.human_attribute_name(:punches), '2fr'), *time_card_total_pdf_columns],
      rows: days.map do |day|
        [time_card_day_date(day), day.status_type_name, time_card_day_punches_text(day),
         *TimeCard::TOTALS.map { |total| time_card_day_hours(day.public_send(total)) }]
      end,
      totals: [t('time_cards.show.totals'), '', '', *TimeCard::TOTALS.map { |total| time_card_hours(time_card.public_send(total)) }],
    )
  end

  private

  def time_card_show_menu(time_card)
    Menu.new(name: :show, record: time_card, url: time_card_path(time_card), icon: :eye)
  end

  def time_card_punch_pair(day, pair)
    content_tag(:span, safe_join(pair.map { |punch| time_card_punch(day, punch) }, ' – '), class: 'text-nowrap')
  end

  def time_card_punch(day, punch)
    return punch unless day.manual_punch?(punch)

    content_tag(:span, "#{punch}*", class: 'text-warning-emphasis fw-semibold', title: t('time_cards.show.manual_punch'))
  end

  def time_card_total_xlsx_fields
    TimeCard::TOTALS.map { |total| xlsx_field(TimeCard.human_attribute_name(total)) { |record| time_card_hours(record.public_send(total)) } }
  end

  def time_card_total_pdf_columns
    TimeCard::TOTALS.map { |total| pdf_column(TimeCard.human_attribute_name(total), align: :right) }
  end
end
