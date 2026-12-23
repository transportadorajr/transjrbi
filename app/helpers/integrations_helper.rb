module IntegrationsHelper
  EVOLUTION_LICENSE_URL = 'https://github.com/EvolutionAPI/evolution-api/blob/2.3.8/LICENSE'.freeze

  def integration_status_badge(account)
    return status_badge(t('integrations.status.configured'), kind: :success) if account.configured?

    status_badge(t('integrations.status.not_configured'), kind: :warning)
  end

  def integration_updated_at(account)
    return unless account.updated_at

    content_tag(:p, t('integrations.accounts.edit.updated_at', time: l(account.updated_at, format: :date_time)), class: 'form-card-subtitle')
  end

  def integration_secret_input(form, attribute, required: true, missing_hint: t('integrations.accounts.edit.secret_missing_hint'))
    stored = form.object.account.public_send(attribute).present?

    form.input attribute, as: :password, required: required && !stored, hint: stored ? t('integrations.accounts.edit.secret_stored_hint') : missing_hint,
                          input_html: { class: 'form-control', autocomplete: 'new-password', value: nil }
  end
end
