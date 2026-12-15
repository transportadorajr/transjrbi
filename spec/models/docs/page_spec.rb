require 'rails_helper'

describe Docs::Page do
  context 'with pages at the root and inside a section' do
    before do
      use_docs_files(
        '01-inicio.md' => "# Como usar\n\nTexto inicial.\n",
        '02-fretes/index.md' => "# Fretes\n\nVisão geral dos fretes.\n",
        '02-fretes/02-ranking.md' => "# Ranking de fretes\n\nComo ler o ranking.\n",
        '02-fretes/01-faturamento.md' => "# Faturamento\n\nComo ler o faturamento.\n",
        'changelog/2026-12-15-inicio.md' => changelog_file(title: 'Início', date: Date.new(2026, 12, 15)),
      )
    end

    it 'reads every page except the changelog, ordered by the numeric prefix' do
      expect(described_class.all.map(&:slug)).to eq(%w[inicio fretes/faturamento fretes/ranking fretes])
    end

    it 'takes the title from the first heading' do
      expect(described_class.find('fretes/ranking').title).to eq('Ranking de fretes')
    end

    it 'uses the first root page as the home page' do
      expect(described_class.home.slug).to eq('inicio')
    end

    it 'groups the pages by section, with the section index first and its title as the section title' do
      sections = described_class.sections

      expect(sections.map(&:title)).to eq([nil, 'Fretes'])
      expect(sections.last.pages.map(&:slug)).to eq(%w[fretes fretes/faturamento fretes/ranking])
    end

    it 'renders the body without the title heading' do
      html = described_class.find('inicio').body_html

      expect(html).to eq("<p>Texto inicial.</p>\n")
    end

    it 'returns nil for an unknown slug' do
      expect(described_class.find('desconhecida')).to be_nil
    end
  end

  context 'with raw HTML in the markdown' do
    before do
      use_docs_files('inicio.md' => "# Início\n\n<script>alert('x')</script>\n\n| Coluna | Valor |\n| --- | --- |\n| A | 1 |\n")
    end

    it 'escapes the HTML and renders tables' do
      html = described_class.find('inicio').body_html

      expect(html).not_to include('<script>')
      expect(html).to include('<table>')
    end
  end

  context 'without a heading' do
    before { use_docs_files('perguntas_frequentes.md' => "Sem título.\n") }

    it 'takes the title from the file name' do
      expect(described_class.find('perguntas_frequentes').title).to eq('Perguntas frequentes')
    end
  end

  context 'with changelog entries for the page' do
    before do
      use_docs_files(
        'inicio.md' => "# Início\n",
        'outra.md' => "# Outra\n",
        'changelog/2026-12-01-outra.md' => changelog_file(title: 'Outra', date: Date.new(2026, 12, 1), pages: %w[outra]),
        'changelog/2026-12-15-inicio.md' => changelog_file(title: 'Início', date: Date.new(2026, 12, 15), pages: %w[inicio outra]),
      )
    end

    it 'lists the entries that touch it' do
      expect(described_class.find('outra').changelog_entries.map(&:title)).to eq(%w[Início Outra])
      expect(described_class.find('inicio').changelog_entries.map(&:title)).to eq(%w[Início])
    end
  end

  context 'with the real user documentation' do
    it 'has a home page and a title for every page' do
      expect(described_class.home).to be_present
      expect(described_class.all).to all(have_attributes(title: be_present))
    end

    it 'has unique slugs' do
      expect(described_class.slugs).to eq(described_class.slugs.uniq)
    end
  end
end
