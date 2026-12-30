module EmptyLegsHelper
  EMPTY_LEG_TOGGLE_BUTTONS = {
    disregard: { icon: :'slash-circle', class: 'btn btn-outline-danger btn-round' },
    regard: { icon: :'arrow-counterclockwise', class: 'btn btn-outline-success btn-round' },
  }.freeze

  def empty_legs_menu(empty_leg)
    menus = []

    menus << empty_leg_show_menu(empty_leg) if can?(:read, :empty_legs)

    menus
  end

  def empty_leg_toggle_button(trip, disregard:, regard:)
    return unless can?(:update, :empty_legs)

    action = trip.empty_leg_disregarded? ? :regard : :disregard
    options = EMPTY_LEG_TOGGLE_BUTTONS.fetch(action)
    path = action == :regard ? regard : disregard

    button_to path, method: :patch, class: options[:class], form_class: 'd-inline-block',
                    data: { turbo_confirm: t("empty_legs.toggle.confirm_#{action}") } do
      concat icon(options[:icon], class: 'me-2')
      concat t("empty_legs.toggle.#{action}")
    end
  end

  def empty_leg_disregarded_notice(trip)
    return unless trip.empty_leg_disregarded?

    detail = t('empty_legs.disregarded.detail', user: trip.empty_leg_disregarded_by&.name || t('tax.blank'),
                                                time: l(trip.empty_leg_disregarded_at, format: :date_time))

    content_tag(:div, class: 'd-flex flex-column flex-md-row align-items-md-center gap-2', id: 'empty_leg_disregarded') do
      concat status_badge(t('empty_legs.disregarded.badge'), kind: :warning)
      concat content_tag(:span, detail, class: 'text-body-secondary')
    end
  end

  def empty_leg_manifest_link(manifest, code)
    return code.to_s unless manifest
    return manifest.number unless manifest.active? && can?(:read, :manifests)

    link_to manifest.number, manifest_return_path(manifest), class: 'fw-semibold text-decoration-none', data: { turbo_frame: '_top' }
  end

  def empty_leg_previous_trip_link(empty_leg)
    return empty_leg_manifest_link(empty_leg.previous_manifest, empty_leg.previous_manifest_code) if empty_leg.previous_manifest_code

    empty_leg_ce_link(empty_leg.previous_transport_document, empty_leg.previous_transport_document_code)
  end

  def empty_leg_next_trip_link(empty_leg)
    return empty_leg_manifest_link(empty_leg.next_manifest, empty_leg.next_manifest_code) if empty_leg.next_manifest_code

    empty_leg_ce_link(empty_leg.next_transport_document, empty_leg.next_transport_document_code)
  end

  def empty_leg_ce_link(transport_document, code)
    return code.to_s unless transport_document

    label = t('empty_legs.ce', number: transport_document.number)
    return label unless transport_document.active? && can?(:read, :transport_documents)

    link_to label, transport_document_return_path(transport_document), class: 'fw-semibold text-decoration-none', data: { turbo_frame: '_top' }
  end

  def empty_leg_location(location)
    return t('tax.blank') unless location

    [location.street, tax_city(location.city, location.state)].compact_blank.join(' - ')
  end

  def empty_leg_total(total)
    t('empty_legs.distance', distance: number_with_precision(total, precision: 2))
  end

  def empty_leg_average(average_km)
    return t('tax.blank') unless average_km

    empty_leg_total(average_km)
  end

  def empty_leg_loading_macro_region(empty_leg)
    empty_leg[:loading_macro_region_name] || t('empty_legs.index.no_macro_region')
  end

  def empty_leg_macro_region_options(macro_regions)
    options = macro_regions.map { |macro_region| [macro_region_label(macro_region), macro_region.id] }

    options_for_select(options + [[t('empty_legs.index.no_macro_region'), MacroRegion::OTHERS]], params[:macro_region_id])
  end

  def empty_leg_customer_group_options(customer_groups)
    options_for_select(customer_groups.map { |customer_group| [customer_group.name, customer_group.id] }, params[:customer_group_id])
  end

  def empty_legs_review_filter?
    params[:review] == '1'
  end

  def empty_legs_average_base(dashboard)
    return if dashboard.legs_count.zero?

    content_tag(:p, t('empty_legs.index.average_base', count: dashboard.measured_count, zero_km: dashboard.zero_km_count),
                class: 'small text-body-secondary mb-4', id: 'empty_legs_average_base')
  end

  def empty_leg_plate(empty_leg)
    return empty_leg.plate unless empty_leg.pending_review?

    safe_join([empty_leg.plate, status_badge(t('empty_legs.review.badge'), kind: :warning)], ' ')
  end

  def empty_leg_repeated_documents_alert(manifests)
    return if manifests.empty?

    links = safe_join(manifests.map { |manifest| empty_leg_manifest_link(manifest, manifest.code) }, ', ')

    content_tag(:div, class: 'alert alert-warning mb-4', id: 'empty_leg_review', role: 'alert') do
      concat content_tag(:p, t('empty_legs.review.title'), class: 'fw-semibold mb-1')
      concat content_tag(:p, safe_join([t('empty_legs.review.text'), links], ' '), class: 'mb-0')
    end
  end

  def empty_leg_overlap(empty_leg)
    render('empty_legs/overlap', empty_leg:) if empty_leg.overlapping?
  end

  def empty_leg_review_button(empty_leg)
    return unless can?(:update, :empty_legs) && empty_leg.pending_review?

    link_to new_empty_leg_review_path(empty_leg, return_to: params[:return_to]), class: 'btn btn-primary btn-round', data: { turbo_stream: true } do
      concat icon(:'clipboard-check', class: 'me-2')
      concat t('empty_leg_reviews.form.title')
    end
  end

  def empty_leg_reviews_history(reviews)
    render('empty_leg_reviews/history', reviews:) if reviews.any?
  end

  def empty_leg_review_badge(review)
    status_badge(review.decision_type_name, kind: review.confirmed? ? :success : :warning)
  end

  def empty_leg_review_author(review)
    t('empty_leg_reviews.history.author', user: tax_value(review.user&.name), time: tax_time(review.created_at))
  end

  def empty_leg_distance(empty_leg)
    return empty_leg.status_type_name unless empty_leg.calculated?

    t('empty_legs.distance', distance: number_with_precision(empty_leg.distance_km, precision: 2))
  end

  private

  def empty_leg_show_menu(empty_leg)
    Menu.new(name: :show, record: empty_leg, url: empty_leg_path(empty_leg, return_to: request.fullpath), icon: :eye)
  end
end
