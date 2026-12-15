require 'rails_helper'

describe Docs::ChangelogEntry do
  context 'with entries of different dates' do
    before do
      use_docs_files(
        'inicio.md' => "# Início\n",
        'changelog/2026-11-30-antiga.md' => changelog_file(title: 'Antiga', date: Date.new(2026, 11, 30), pages: %w[inicio]),
        'changelog/2026-12-15-nova.md' => changelog_file(title: 'Nova', date: Date.new(2026, 12, 15), pages: %w[inicio],
                                                         reason: 'Para **facilitar**.', body: "- Item novo\n"),
      )
    end

    it 'lists the most recent first' do
      expect(described_class.all.map(&:title)).to eq(%w[Nova Antiga])
    end

    it 'reads the front matter and renders the body and the reason' do
      entry = described_class.find('2026-12-15-nova')

      expect(entry).to be_valid
      expect(entry).to have_attributes(date: Date.new(2026, 12, 15), pages: %w[inicio], to_param: '2026-12-15-nova')
      expect(entry.body_html).to eq("<ul>\n<li>Item novo</li>\n</ul>\n")
      expect(entry.reason_html).to eq("<p>Para <strong>facilitar</strong>.</p>\n")
      expect(entry.documented_pages.map(&:title)).to eq(%w[Início])
    end
  end

  context 'with a date different from the file name' do
    before do
      use_docs_files('changelog/2026-12-15-nova.md' => changelog_file(title: 'Nova', date: Date.new(2026, 12, 14)))
    end

    it 'is invalid' do
      entry = described_class.find('2026-12-15-nova')

      expect(entry).not_to be_valid
      expect(entry.errors.full_messages).to eq(['Data deve ser a mesma data do nome do arquivo'])
    end
  end

  context 'with a page that does not exist' do
    before do
      use_docs_files('changelog/2026-12-15-nova.md' => changelog_file(title: 'Nova', date: Date.new(2026, 12, 15), pages: %w[sumiu]))
    end

    it 'is invalid' do
      entry = described_class.find('2026-12-15-nova')

      expect(entry).not_to be_valid
      expect(entry.errors.full_messages).to eq(['Páginas não encontradas: sumiu'])
    end
  end

  context 'with a file name out of the pattern and no front matter' do
    before { use_docs_files('changelog/novidade.md' => "Sem cabeçalho.\n") }

    it 'is invalid' do
      entry = described_class.find('novidade')

      expect(entry).not_to be_valid
      expect(entry.errors.full_messages).to contain_exactly(
        'O nome do arquivo deve seguir o padrão AAAA-MM-DD-titulo.md', 'Título não pode ficar em branco', 'Data não pode ficar em branco',
        'Por quê não pode ficar em branco', 'O que mudou não pode ficar em branco'
      )
    end
  end

  context 'with an invalid YAML front matter' do
    before { use_docs_files('changelog/2026-12-15-nova.md' => "---\ntitle: [aberto\n---\nCorpo\n") }

    it 'is invalid instead of raising' do
      expect(described_class.find('2026-12-15-nova')).not_to be_valid
    end
  end

  context 'with the real user documentation' do
    it 'has only valid entries' do
      invalid = described_class.all.reject(&:valid?).to_h { |entry| [entry.slug, entry.errors.full_messages] }

      expect(invalid).to eq({})
    end
  end
end
