class GerensatDocsController < BaseController
  def show
    authorize!(:read, :gerensat_docs)

    @base_url = Gerensat::DEFAULT_URL
    @authentication = Gerensat::Endpoint.authentication
    @endpoint_groups = Gerensat::Endpoint.grouped
  end
end
