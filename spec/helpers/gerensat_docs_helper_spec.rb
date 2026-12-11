require 'rails_helper'

describe GerensatDocsHelper do
  let(:required) { Gerensat::Endpoint::Parameter.new(name: 'placa', location: :body, type: :string, required: true) }
  let(:optional) { Gerensat::Endpoint::Parameter.new(name: 'cod_evento', location: :path, type: :integer, required: false) }

  describe '#gerensat_method_badge' do
    it 'renders the HTTP method' do
      expect(helper.gerensat_method_badge(Gerensat::Endpoint.find(:vehicles))).to eq('<span class="badge bg-success gerensat-method">POST</span>')
    end
  end

  describe '#gerensat_group_name' do
    it 'translates the group' do
      expect(helper.gerensat_group_name(:trips)).to eq('Viagens e SM')
    end
  end

  describe '#gerensat_group_dom_id' do
    it 'builds an HTML id from the group' do
      expect(helper.gerensat_group_dom_id(:vehicle_models)).to eq('gerensat-group-vehicle-models')
    end
  end

  describe '#gerensat_endpoints_count' do
    it 'counts the endpoints of a group' do
      expect(helper.gerensat_endpoints_count([1])).to include('1 endpoint<')
      expect(helper.gerensat_endpoints_count([1, 2])).to include('2 endpoints')
    end
  end

  describe '#gerensat_parameters' do
    it 'says there are no parameters when the endpoint has none' do
      expect(helper.gerensat_parameters(Gerensat::Endpoint.find(:vehicles))).to include('Sem parâmetros.')
    end

    it 'renders the parameters table otherwise' do
      html = helper.gerensat_parameters(Gerensat::Endpoint.find(:vehicle))

      expect(html).to include('<table', 'cod_veiculo', 'Caminho', 'Inteiro')
    end
  end

  describe '#gerensat_parameter_location and #gerensat_parameter_type' do
    it 'translates where the parameter goes and its type' do
      expect(helper.gerensat_parameter_location(required)).to eq('Corpo')
      expect(helper.gerensat_parameter_location(optional)).to eq('Caminho')
      expect(helper.gerensat_parameter_type(required)).to eq('Texto')
      expect(helper.gerensat_parameter_type(optional)).to eq('Inteiro')
    end
  end

  describe '#gerensat_parameter_requirement' do
    it 'renders a red badge for a required parameter' do
      expect(helper.gerensat_parameter_requirement(required)).to include('Obrigatório', 'text-danger')
    end

    it 'renders a grey badge for an optional parameter' do
      expect(helper.gerensat_parameter_requirement(optional)).to include('Opcional', 'text-secondary')
    end
  end

  describe '#gerensat_json_block' do
    it 'escapes the JSON inside a scrollable block' do
      expect(helper.gerensat_json_block('{"a": "<b>"}')).to eq('<pre class="gerensat-json" tabindex="0"><code>{&quot;a&quot;: &quot;&lt;b&gt;&quot;}</code></pre>')
    end
  end

  describe '#gerensat_response_format' do
    it 'shows the status, result and id envelope' do
      expect(helper.gerensat_response_format).to include('&quot;status&quot;: true', '&quot;result&quot;: {}', '&quot;id&quot;: 1')
    end
  end
end
