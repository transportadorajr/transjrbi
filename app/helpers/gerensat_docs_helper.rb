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
end
