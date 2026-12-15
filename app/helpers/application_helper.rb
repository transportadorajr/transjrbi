module ApplicationHelper
  COUNTER_ICONS = { dark: 'grid', success: 'check-circle', danger: 'x-circle', warning: 'exclamation-circle', primary: 'bar-chart' }.freeze
  NON_FILTER_PARAMS = %w[page sort direction].freeze
  AUTO_REFRESH_INTERVAL = 5.minutes
  TV_AUTO_REFRESH_ACTIONS = %w[index show].freeze

  def current_return_path
    return request.fullpath unless request.format.turbo_stream? || request.headers['Turbo-Frame'].present?

    referer = URI.parse(request.referer.to_s)
    referer.request_uri if referer.host == request.host
  rescue URI::InvalidURIError
    nil
  end

  def icon(name, options = {})
    tag.i(**options, class: ['bi', "bi-#{name}", options[:class]], aria: { hidden: true })
  end

  def page_header_tag(title, subtitle: nil, note: nil, back_path: nil, back_title: nil, wrapper_class: nil, &actions)
    content_tag :div, class: ['page-header', wrapper_class].compact.join(' ') do
      concat(page_header_title_tag(title, subtitle:, note:, back_path:, back_title:))
      concat(content_tag(:div, capture(&actions), class: 'page-actions')) if block_given?
    end
  end

  def auth_header_tag(title, subtitle: nil)
    safe_join([content_tag(:h2, title, class: 'auth-title'), (content_tag(:p, subtitle, class: 'auth-subtitle') if subtitle.present?)])
  end

  def pdf_export_button
    path = url_for(request.query_parameters.symbolize_keys.except(:page).merge(format: :pdf))

    link_to path, class: 'btn btn-outline-danger btn-round', target: '_blank', rel: 'noopener', title: t('shared.export_pdf') do
      concat icon(:'file-earmark-pdf', class: 'me-md-2')
      concat content_tag(:span, t('shared.export_pdf'), class: 'd-none d-md-inline')
    end
  end

  def xlsx_export_button
    path = url_for(request.query_parameters.symbolize_keys.except(:page).merge(format: :xlsx))

    link_to path, class: 'btn btn-outline-success btn-round', title: t('shared.export_xlsx'), data: { turbo: false } do
      concat icon(:'file-earmark-spreadsheet', class: 'me-md-2')
      concat content_tag(:span, t('shared.export_xlsx'), class: 'd-none d-md-inline')
    end
  end

  def xlsx_field(header, type = :string, &)
    Export::Field.computed(header, type, &)
  end

  def create_button(title, path = new_record_path, **)
    link_to path, class: 'btn btn-primary btn-primary-action btn-round', ** do
      concat icon(:'plus-circle', class: 'me-2')
      concat title
    end
  end

  def link_to_filters(modal_id, applied: filters_applied?, **options)
    css_class = options.fetch(:class, 'btn btn-sm btn-primary btn-round ms-1')

    safe_join([
                clear_filters_button(css_class, applied:),
                link_to(icon(:funnel), modal_id, data: { bs_toggle: :modal }, class: css_class, aria: { label: t('shared.filters') }),
              ])
  end

  def link_to_action(action, entity, path, icon:, data: {}, color: nil, **options)
    title = action_i18n(:tooltips, action, entity)
    confirm = action_i18n(:confirms, action, entity)

    data = { **data }
    data[:turbo_confirm] ||= confirm if confirm.present?

    color ||= action_color(action)

    klass = options.delete(:class)
    klass = [klass, 'btn', "btn-outline-#{color}", 'btn-sm', 'btn-icon'].compact.join(' ')

    link_to icon(icon), path, class: klass, title:, aria: { label: title }, **options, data:
  end

  def action_color(action)
    return :danger if %i[destroy deactivate].include?(action)
    return :success if action == :activate

    :dark
  end

  def action_i18n(scope, action, model)
    key = [:helpers, scope, model.class.model_name.i18n_key, action].join('.')

    t(key, model: model.confirmation_name) if I18n.exists?(key)
  end

  def counter_card(kind, label, value, col_class: 'col-12 col-md-4', icon: COUNTER_ICONS.fetch(kind.to_sym, 'circle'))
    content_tag :div, class: "counter-card #{col_class}" do
      content_tag :div, class: 'card h-100' do
        content_tag :div, class: 'counter-card-body' do
          concat content_tag(:div, class: "counter-icon-wrap icon-#{kind}") {
            content_tag(:i, nil, class: "bi bi-#{icon}")
          }
          concat content_tag(:div, class: 'counter-card-info') {
            concat content_tag(:p, label, class: 'counter-label')
            concat content_tag(:strong, value, class: "counter-value value-#{kind} d-block")
          }
        end
      end
    end
  end

  def status_badge(status, kind: :success)
    content_tag :span, status, class: "badge bg-#{kind}-subtle text-#{kind} px-3 py-2 rounded-pill"
  end

  def auto_refresh_data(data = {})
    return data if tv_mode?

    auto_refresh_attributes(data)
  end

  def tv_mode?
    user_signed_in? && current_user.tv?
  end

  def layout_body_data
    return { controller: 'sidebar' } unless tv_mode?

    data = { controller: 'sidebar', sidebar_collapsed_value: true }
    TV_AUTO_REFRESH_ACTIONS.include?(action_name) ? auto_refresh_attributes(data) : data
  end

  def typst_currency(amount)
    number_to_currency(amount || 0).gsub('$', '\$')
  end

  private

  def auto_refresh_attributes(data)
    data.merge(controller: [data[:controller], 'auto-refresh'].compact.join(' '),
               auto_refresh_interval_value: AUTO_REFRESH_INTERVAL.in_milliseconds)
  end

  def clear_filters_button(css_class, applied:)
    title = t('shared.clear_filters')
    label = safe_join([icon(:'x-circle', class: 'me-md-1'), content_tag(:span, title, class: 'd-none d-md-inline')])
    return link_to(label, url_for(only_path: true), class: css_class, title:, aria: { label: title }) if applied

    button_tag(label, type: :button, disabled: true, class: css_class, title:, aria: { label: title })
  end

  def filters_applied?
    request.query_parameters.except(*NON_FILTER_PARAMS).values.any?(&:present?)
  end

  def new_record_path
    send("new_#{controller_name.singularize}_path")
  end

  def page_header_title_tag(title, subtitle:, note:, back_path:, back_title:)
    return page_header_title_with_back_tag(title, back_path, back_title) if back_path

    content_tag :div, class: 'page-header-title' do
      concat content_tag(:h1, title, class: 'page-title')
      concat content_tag(:p, subtitle, class: 'page-subtitle') if subtitle.present?
      concat content_tag(:p, note, class: 'page-note') if note.present?
    end
  end

  def page_header_title_with_back_tag(title, back_path, back_title)
    content_tag :div, class: 'd-flex align-items-center gap-3 page-header-title' do
      concat link_to(icon(:'arrow-left'), back_path, class: 'btn-back', title: back_title, aria: { label: back_title })
      concat content_tag(:h1, title, class: 'page-title')
    end
  end
end
