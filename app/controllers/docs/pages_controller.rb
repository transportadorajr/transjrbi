module Docs
  class PagesController < Docs::BaseController
    def index
      @page = Docs::Page.home
      not_found! unless @page

      render :show
    end

    def show
      @page = Docs::Page.find(params.expect(:path))
      not_found! unless @page
    end
  end
end
