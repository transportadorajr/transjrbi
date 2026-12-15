require 'rails_helper'

describe 'User documentation changelog', :docs do
  let!(:user) { create(:user) }

  before { login_as(user, scope: :user) }

  context 'with entries of different dates' do
    before do
      use_docs_files(
        '01-inicio.md' => "# Como usar a documentação\n",
        '02-fretes.md' => "# Fretes\n",
        'changelog/2026-11-30-ranking.md' => changelog_file(title: 'Ranking de fretes', date: Date.new(2026, 11, 30), pages: %w[fretes]),
        'changelog/2026-12-15-portal.md' => changelog_file(
          title: 'Portal de documentação', date: Date.new(2026, 12, 15), pages: %w[inicio fretes],
          reason: 'Para os usuários **tirarem dúvidas** sozinhos.', body: "- Páginas por assunto\n- Área de novidades\n"
        ),
      )
    end

    scenario 'lists the entries from the most recent' do
      visit docs_root_path
      within('#sidebar') { click_on 'Novidades' }

      expect(page).to have_current_path(docs_changelog_entries_path)
      expect(page).to have_css('.page-header h1.page-title', text: 'Novidades')
      expect(Docs::ChangelogEntry.all.size).to eq(2)
      expect(html_table_to_rows).to eq([
                                         %w[Título Data Páginas Ações],
                                         ['Portal de documentação 15/12/2026', '15/12/2026', 'Como usar a documentação, Fretes', ''],
                                         ['Ranking de fretes 30/11/2026', '30/11/2026', 'Fretes', ''],
                                       ])
    end

    scenario 'shows what changed, why and the related pages' do
      visit docs_changelog_entries_path
      click_on 'Portal de documentação'

      expect(page).to have_current_path(docs_changelog_entry_path('2026-12-15-portal'))
      expect(page).to have_css('.page-header h1.page-title', text: 'Portal de documentação')
      expect(page).to have_text('15 de dezembro de 2026')
      expect(all('.docs-section-title').map(&:text)).to eq(['O que mudou', 'Por quê', 'Páginas relacionadas'])
      expect(all('.docs-content li').map(&:text)).to eq(['Páginas por assunto', 'Área de novidades'])
      expect(page).to have_css('.docs-content strong', text: 'tirarem dúvidas')

      within('.docs-related-pages') { click_on 'Fretes' }

      expect(page).to have_current_path('/fretes')
    end

    scenario 'lists the entries on a phone with the date under the title', :js do
      use_mobile_screen
      visit docs_changelog_entries_path

      expect(html_table_to_rows).to eq([
                                         %w[TÍTULO AÇÕES],
                                         ['Portal de documentação 15/12/2026', ''],
                                         ['Ranking de fretes 30/11/2026', ''],
                                       ])
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end

    scenario 'answers 404 for an entry that does not exist' do
      visit docs_changelog_entry_path('2026-01-01-desconhecida')

      expect(page.status_code).to eq(404)
    end
  end

  context 'with more entries than a page holds' do
    before do
      entries = (1..12).to_h do |day|
        date = Date.new(2026, 12, day)
        ["changelog/#{date.iso8601}-mudanca.md", changelog_file(title: "Mudança do dia #{day}", date:)]
      end
      use_docs_files({ 'inicio.md' => "# Início\n" }.merge(entries))
    end

    scenario 'paginates the entries' do
      visit docs_changelog_entries_path

      expect(Docs::ChangelogEntry.all.size).to eq(12)
      expect(html_table_to_rows.drop(1).map(&:first)).to eq((3..12).to_a.reverse.map { |day| "Mudança do dia #{day} #{format('%02d', day)}/12/2026" })

      within('.table-pagination') { click_on '2' }

      expect(html_table_to_rows.drop(1).map(&:first)).to eq(['Mudança do dia 2 02/12/2026', 'Mudança do dia 1 01/12/2026'])
    end
  end

  context 'without entries' do
    before { use_docs_files('inicio.md' => "# Início\n") }

    scenario 'shows the empty state' do
      visit docs_changelog_entries_path

      expect(page).to have_text('Nenhuma novidade publicada ainda.')
      expect(page).to have_no_table
    end
  end
end
