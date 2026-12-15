module Docs
  module Markdown
    OPTIONS = {
      parse: { smart: true },
      render: { unsafe: false, escape: true },
      extension: { table: true, strikethrough: true, autolink: true, tasklist: false, header_ids: nil },
    }.freeze

    PLUGINS = { syntax_highlighter: nil }.freeze

    module_function

    def render(text)
      Commonmarker.to_html(text.to_s.dup.force_encoding(Encoding::UTF_8), options: OPTIONS, plugins: PLUGINS)
    end
  end
end
