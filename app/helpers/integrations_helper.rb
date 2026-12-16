module IntegrationsHelper
  def integration_dom_id(integration)
    "integration_#{integration.key}"
  end

  def integration_status_badge(integration)
    return status_badge(t('integrations.status.configured'), kind: :success) if integration.configured?

    status_badge(t('integrations.status.not_configured'), kind: :warning)
  end

  def integration_updated_at(integration)
    return unless integration.updated_at

    content_tag(:p, t('integrations.index.updated_at', time: l(integration.updated_at, format: :date_time)), class: 'small text-muted mb-0')
  end

  def integration_edit_button(integration)
    return unless can?(:update, :integrations)

    link_to public_send(:"edit_integrations_#{integration.key}_account_path"), class: 'btn btn-outline-secondary btn-round mt-auto align-self-start' do
      safe_join([icon(:pencil, class: 'me-2'), t('integrations.index.edit')])
    end
  end

  def integration_secret_input(form, attribute, required: true)
    stored = form.object.account.public_send(attribute).present?

    form.input attribute, as: :password, required: required && !stored, hint: integration_secret_hint(stored),
                          input_html: { class: 'form-control', autocomplete: 'new-password', value: nil }
  end

  private

  def integration_secret_hint(stored)
    t(stored ? 'integrations.accounts.edit.secret_stored_hint' : 'integrations.accounts.edit.secret_missing_hint')
  end
end
