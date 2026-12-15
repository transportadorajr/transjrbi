require 'rails_helper'

describe DocsHelper do
  describe '#docs_markdown' do
    it 'keeps tables and links and drops scripts and inline styles' do
      html = helper.docs_markdown('<table><tr><td style="color: red">1</td></tr></table><a href="/inicio" onclick="x()">Início</a><script>x()</script>')

      expect(html).to eq('<div class="docs-content"><table><tbody><tr><td>1</td></tr></tbody></table><a href="/inicio">Início</a>x()</div>')
    end
  end

  describe '#docs_options_menu_item' do
    it 'links to the docs host telling the module the user came from' do
      helper.request.host = Rails.application.config.x.logistics_host

      expect(helper.docs_options_menu_item).to include("href=\"http://#{Rails.application.config.x.docs_host}/?from=logistica\"")
    end

    it 'tells the maintenance module when the user comes from it' do
      helper.request.host = Rails.application.config.x.maintenance_host

      expect(helper.docs_options_menu_item).to include("href=\"http://#{Rails.application.config.x.docs_host}/?from=manutencao\"")
    end

    it 'is hidden on the docs host' do
      helper.request.host = Rails.application.config.x.docs_host

      expect(helper.docs_options_menu_item).to be_nil
    end
  end

  describe '#docs_related_pages' do
    before do
      use_docs_files(
        'inicio.md' => "# Início\n",
        'changelog/2026-12-15-com-paginas.md' => changelog_file(title: 'Com páginas', date: Date.new(2026, 12, 15), pages: %w[inicio]),
        'changelog/2026-12-14-sem-paginas.md' => changelog_file(title: 'Sem páginas', date: Date.new(2026, 12, 14)),
      )
    end

    it 'links the pages of the entry' do
      html = helper.docs_related_pages(Docs::ChangelogEntry.find('2026-12-15-com-paginas'))

      expect(html).to include('Páginas relacionadas', '<a href="/inicio">Início</a>')
    end

    it 'renders nothing when the entry touches no page' do
      expect(helper.docs_related_pages(Docs::ChangelogEntry.find('2026-12-14-sem-paginas'))).to be_nil
    end
  end
end
