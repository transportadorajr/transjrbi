module DocsFilesHelper
  def use_docs_files(files)
    root = Pathname(Dir.mktmpdir('docs'))
    docs_roots << root
    files.each do |path, content|
      file = root.join(path)
      file.dirname.mkpath
      file.write(content)
    end

    stub_const('Docs::Page::ROOT', root)
    stub_const('Docs::ChangelogEntry::ROOT', root.join(Docs::Page::CHANGELOG_DIRECTORY))
  end

  def docs_roots
    @docs_roots ||= []
  end

  def changelog_file(title:, date:, pages: [], reason: 'Motivo da mudança.', body: 'O que mudou.')
    front_matter = { 'title' => title, 'date' => date, 'pages' => pages, 'reason' => reason }.compact

    "#{front_matter.to_yaml}---\n#{body}\n"
  end
end

RSpec.configure do |config|
  config.include DocsFilesHelper

  config.after do
    docs_roots.each { |root| FileUtils.rm_rf(root) }
  end
end
