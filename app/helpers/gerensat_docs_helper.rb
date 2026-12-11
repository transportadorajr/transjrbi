module GerensatDocsHelper
  def gerensat_method_badge(endpoint)
    content_tag :span, endpoint.http_method, class: 'badge bg-success gerensat-method'
  end

  def gerensat_group_name(group)
    t(group, scope: 'gerensat_docs.groups')
  end

  def gerensat_group_dom_id(group)
    "gerensat-group-#{group.to_s.dasherize}"
  end

  def gerensat_endpoints_count(endpoints)
    content_tag :span, t('gerensat_docs.endpoints_count', count: endpoints.size), class: 'badge bg-secondary-subtle text-secondary ms-2'
  end

  def gerensat_parameters(endpoint)
    return content_tag(:p, t('gerensat_docs.no_parameters'), class: 'text-body-secondary small mb-0') if endpoint.parameters.empty?

    render 'gerensat_docs/parameters', parameters: endpoint.parameters
  end

  def gerensat_parameter_location(parameter)
    t(parameter.location, scope: 'gerensat_docs.locations')
  end

  def gerensat_parameter_type(parameter)
    t(parameter.type, scope: 'gerensat_docs.types')
  end

  def gerensat_parameter_requirement(parameter)
    return status_badge(t('gerensat_docs.requirements.required'), kind: :danger) if parameter.required?

    status_badge(t('gerensat_docs.requirements.optional'), kind: :secondary)
  end

  def gerensat_json_block(json)
    content_tag :pre, content_tag(:code, json), class: 'gerensat-json', tabindex: 0
  end

  def gerensat_response_format
    gerensat_json_block(JSON.pretty_generate(Gerensat::Endpoint::RESPONSE_FORMAT))
  end

  def gerensat_execute_section(endpoint)
    return render('gerensat_docs/execute_form', endpoint:) if endpoint.executable?
    return if endpoint.group == Gerensat::Endpoint::AUTHENTICATION_GROUP

    render 'gerensat_docs/execute_unavailable'
  end

  def gerensat_parameter_input(form, endpoint, parameter)
    id = "#{endpoint.dom_id}-#{parameter.name.dasherize}"

    content_tag :div, class: 'col-12 col-lg-4' do
      next gerensat_boolean_input(form, parameter, id) if parameter.type == :boolean

      safe_join([form.label(parameter.name, parameter.name, for: id, class: 'form-label fw-medium'), gerensat_value_input(form, parameter, id)])
    end
  end

  def gerensat_execution_result(form, response_json, error_message)
    return gerensat_execution_failure(form.errors.full_messages) if form.errors.any?
    return gerensat_execution_failure([error_message]) if error_message.present?

    safe_join([content_tag(:p, t('gerensat_docs.execute.success'), class: 'text-success small'), gerensat_json_block(response_json)])
  end

  private

  def gerensat_value_input(form, parameter, id)
    options = { id:, required: parameter.required?, class: 'form-control bg-light' }
    return form.date_field(parameter.name, options) if parameter.type == :date

    form.text_field(parameter.name, options.merge(inputmode: 'numeric', pattern: '[0-9]*', autocomplete: 'off'))
  end

  def gerensat_boolean_input(form, parameter, id)
    content_tag :div, class: 'form-check' do
      safe_join([
                  form.check_box(parameter.name, { id:, class: 'form-check-input' }, 'true', 'false'),
                  form.label(parameter.name, "#{parameter.name}: #{t('gerensat_docs.execute_form.checked')}", for: id, class: 'form-check-label'),
                ])
    end
  end

  def gerensat_execution_failure(messages)
    content_tag :div, class: 'alert alert-danger mb-0', role: 'alert' do
      safe_join([content_tag(:p, t('gerensat_docs.execute.failure'), class: 'fw-semibold mb-1'),
                 content_tag(:ul, safe_join(messages.map { |message| content_tag(:li, message) }), class: 'mb-0')])
    end
  end
end
