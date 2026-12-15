module Docs
  class ChangelogEntriesController < Docs::BaseController
    def index
      @changelog_entries = listing_page(Docs::ChangelogEntry.all)
    end

    def show
      @changelog_entry = Docs::ChangelogEntry.find(params.expect(:id))
      not_found! unless @changelog_entry
    end
  end
end
