class GerensatDocsController < BaseController
  def show
    authorize!(:read, :gerensat_docs)

    @base_url = Gerensat::DEFAULT_URL
    @authentication = Gerensat::Endpoint.authentication
    @endpoint_groups = Gerensat::Endpoint.grouped
  end

  def execute
    authorize!(:read, :gerensat_docs)

    @endpoint = Gerensat::Endpoint.find(params.expect(:endpoint))
    return head(:not_found) unless @endpoint&.executable?

    @form = GerensatRequestForm.new(endpoint: @endpoint, values: execute_values)
    return render(formats: :turbo_stream, status: :unprocessable_content) unless @form.valid?

    run_endpoint
  end

  private

  def run_endpoint
    @response_json = Gerensat::ExecuteEndpointCommand.call(@endpoint, @form.arguments)
    render formats: :turbo_stream
  rescue Gerensat::Error => e
    @error_message = e.message
    render formats: :turbo_stream, status: :unprocessable_content
  end

  def execute_values
    names = @endpoint.parameters.map(&:name)
    params.fetch(:values, {}).permit(*names).to_h
  end
end
