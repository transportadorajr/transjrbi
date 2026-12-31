module CopilotConnectionsHelper
  COPILOT_CONNECTION_FRAME_ID = 'copilot_connection'.freeze
  COPILOT_CONNECTION_KINDS = { open: :success, closed: :danger, waiting: :warning, reconnecting: :warning, failed: :danger,
                               inactive: :secondary }.freeze
  COPILOT_WATCH_INTERVAL = 60_000
  COPILOT_WATCHED_STATES = %i[open reconnecting].freeze
  COPILOT_REFRESHABLE_STATES = %i[waiting reconnecting failed].freeze
  COPILOT_QR_CODE_OPTIONS = { module_size: 6, offset: 24, fill: 'fff', color: '000', viewbox: true, use_path: true }.freeze

  def copilot_connection_partial(account)
    account&.configured? ? 'connection' : 'not_configured'
  end

  def copilot_connection_status(connection, instance)
    return render('copilot/connection_statuses/qr_code', connection:) if connection&.qr_code.present?

    state = copilot_connection_state(connection)
    return render('copilot/connection_statuses/connecting') if state == :connecting

    render('copilot/connection_statuses/state', state:, connection:, instance:)
  end

  def copilot_qr_code_tag(code)
    svg = RQRCode::QRCode.new(code, level: :l).as_svg(**COPILOT_QR_CODE_OPTIONS)

    image_tag "data:image/svg+xml;base64,#{Base64.strict_encode64(svg)}", alt: t('copilot.connection_statuses.qr_code.image'), class: 'whatsapp-qr-code'
  end

  def copilot_connection_badge(state)
    status = tag.span(t(state, scope: 'copilot.connection_statuses.status'), class: 'text-wrap')

    status_badge(status, kind: COPILOT_CONNECTION_KINDS.fetch(state))
  end

  def copilot_connection_since(connection)
    return unless connection&.since

    content_tag(:p, t('copilot.connection_statuses.since', time: l(connection.since, format: :date_time)), class: 'small text-muted mb-0')
  end

  def copilot_connection_action(state, instance)
    return copilot_connection_refresh_link(instance) if COPILOT_REFRESHABLE_STATES.include?(state)
    return unless can?(:update, :copilot_connection)

    case state
    when :closed then copilot_connection_start_button(instance)
    when :open then copilot_connection_disconnect_button(instance)
    end
  end

  def copilot_connection_polling_data(state)
    COPILOT_WATCHED_STATES.include?(state) ? { frame_polling_target: 'watched' } : {}
  end

  def copilot_connection_configure_link
    return unless can?(:update, :integrations)

    link_to t('copilot.connections.not_configured.configure'), edit_integrations_evolution_account_path, class: 'btn btn-outline-secondary btn-round px-4'
  end

  private

  def copilot_connection_state(connection)
    return :failed if connection.nil?
    return :waiting if connection.status == :connecting && cannot?(:update, :copilot_connection)

    connection.status
  end

  def copilot_connection_refresh_link(instance)
    link_to t('copilot.connection_statuses.refresh'), copilot_number_connection_status_path(instance), class: 'btn btn-outline-secondary btn-round px-4'
  end

  def copilot_connection_start_button(instance)
    button_to copilot_number_connection_path(instance), class: 'btn btn-primary btn-primary-action btn-round px-4',
                                                        data: { turbo_submits_with: t('copilot.connection_statuses.starting') },
                                                        form: { data: { turbo_frame: '_top' } } do
      safe_join([icon(:'qr-code', class: 'me-2'), t('copilot.connection_statuses.start')])
    end
  end

  def copilot_connection_disconnect_button(instance)
    turbo_confirm = t('copilot.connection_statuses.confirm_disconnect', name: instance.name)

    button_to copilot_number_connection_path(instance), method: :delete, class: 'btn btn-outline-danger btn-round px-4',
                                                        data: { turbo_submits_with: t('copilot.connection_statuses.disconnecting') },
                                                        form: { data: { turbo_frame: '_top', turbo_confirm: } } do
      safe_join([icon(:'x-circle', class: 'me-2'), t('copilot.connection_statuses.disconnect')])
    end
  end
end
