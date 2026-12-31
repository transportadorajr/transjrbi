module TypstHelper
  TYPST_HEADER_FILL = '#1a2a3a'.freeze
  TYPST_BORDER_COLOR = '#cccccc'.freeze
  TYPST_MUTED_COLOR = '#555555'.freeze
  TYPST_BRAND_COLOR = '#2f3095'.freeze
  TYPST_CARD_FILL = '#eef0f8'.freeze
  TYPST_LOGO_PATH = 'app/assets/images/brand/logo-light.svg'.freeze
  TYPST_HIGHLIGHT_COLUMNS = 4
  TYPST_SIGNATURE_HEIGHT = '36pt'.freeze
  NO_BREAK_SPACE = "\u00A0".freeze
  NO_BREAK_SPACE_ENTITY = '&nbsp;'.freeze

  def typst_text(value)
    escaped = value.to_s.gsub('\\', '\\\\\\\\').gsub('"', '\"')

    "\"#{escaped}\"".html_safe
  end

  def typst_markup(markup)
    markup.to_s.html_safe
  end

  def typst_plain(value)
    CGI.unescapeHTML(strip_tags(value.to_s).gsub(NO_BREAK_SPACE_ENTITY, NO_BREAK_SPACE)).gsub(/[ \t\r\n\f\v]+/, ' ').strip
  end

  def typst_page_setup(orientation: :portrait, margin: '(x: 1.5cm, y: 1.5cm)')
    typst_markup(<<~TYPST)
      #set page(
        paper: "a4",
        flipped: #{TypstPdfGenerator.orientation(orientation) == :landscape},
        margin: #{margin},
        footer: context align(center, text(8pt)[##{typst_text(t('typst.page.label'))} #counter(page).display()]),
      )
    TYPST
  end

  def typst_columns(columns)
    typst_markup("(#{columns.map(&:width).join(', ')})")
  end

  def typst_alignments(columns)
    typst_markup("(#{columns.map(&:align).join(', ')})")
  end

  def typst_table_fill(plain_header)
    return typst_markup('none') if plain_header

    typst_markup("(col, row) => if row == 0 { rgb(\"#{TYPST_HEADER_FILL}\") } else { none }")
  end

  def typst_table_text_size(report)
    typst_markup("#set text(size: #{report.text_size})") if report.text_size
  end

  def typst_table_header(labels, plain: false)
    color = plain ? 'black' : 'white'
    cells = labels.map { |label| "text(weight: \"bold\", fill: #{color}, #{typst_text(typst_plain(label))})" }

    typst_markup("table.header(#{cells.join(', ')}),")
  end

  def typst_table_row(values)
    typst_markup("#{values.map { |value| typst_text(typst_plain(value)) }.join(', ')},")
  end

  def typst_table_footer(values)
    return if values.blank?

    cells = values.map { |value| "text(weight: \"bold\", #{typst_text(typst_plain(value))})" }

    typst_markup("table.footer(repeat: false, #{cells.join(', ')}),")
  end

  def typst_subtitle(subtitle)
    return if subtitle.blank?

    typst_markup("#align(center, text(10pt, fill: rgb(\"#{TYPST_MUTED_COLOR}\"), #{typst_text(typst_plain(subtitle))}))")
  end

  def typst_filters(filters)
    return if filters.blank?

    items = filters.map { |label, value| t('shared.pdf.filter_item', label:, value:) }.join(' · ')
    typst_subtitle(t('shared.pdf.filters', items:))
  end

  def typst_highlights(highlights)
    return if highlights.blank?

    cells = highlights.map do |highlight|
      "block(width: 100%, inset: 6pt, stroke: 0.4pt + rgb(\"#{TYPST_BORDER_COLOR}\"), " \
        "[#text(8pt, fill: rgb(\"#{TYPST_MUTED_COLOR}\"), #{typst_text(typst_plain(highlight.label))}) #linebreak() " \
        "#text(11pt, weight: \"bold\", #{typst_text(typst_plain(highlight.value))})])"
    end

    typst_markup("#grid(columns: (1fr,) * #{TYPST_HIGHLIGHT_COLUMNS}, gutter: 6pt, #{cells.join(', ')})\n\n#v(0.6em)")
  end

  def typst_listing_body(report)
    return typst_markup("#align(center, text(10pt, #{typst_text(t('shared.no_content.title'))}))") if report.empty?

    render 'shared/pdf_table', report:
  end

  def typst_records_count(report)
    typst_text(t('typst.records_count', count: report.rows.size))
  end

  def typst_generated_at
    typst_text(t('typst.generated_at', time: l(Time.current, format: :date_time)))
  end

  def typst_section_title(title)
    typst_markup('#block(width: 100%, inset: (x: 4pt, top: 4pt, bottom: 2pt), ' \
                 "underline(text(9pt, weight: \"bold\", fill: black, #{typst_text(typst_plain(title).upcase)})))")
  end

  def typst_field_grid(fields, columns: 2)
    cells = fields.map do |label, value|
      "block(width: 100%, inset: (x: 4pt, y: 3pt), [#text(7pt, weight: \"bold\", fill: rgb(\"#{TYPST_MUTED_COLOR}\"), " \
        "#{typst_text(typst_plain(label).upcase)}) #linebreak() #text(9pt, #{typst_text(typst_plain(value))})])"
    end

    typst_markup("#grid(columns: (1fr,) * #{columns}, row-gutter: 2pt, #{cells.join(', ')})")
  end

  def typst_document_header(title:, company:, document:, subtitle: nil)
    details = [typst_header_line(company, size: 9, weight: :bold), typst_header_line(document, size: 8)]
    heading = [typst_header_line(title, size: 15, weight: :bold, color: TYPST_BRAND_COLOR), (typst_header_line(subtitle, size: 10) if subtitle.present?)]

    typst_markup("#grid(columns: (auto, 1fr), column-gutter: 12pt, align: horizon, #{typst_logo}, " \
                 "stack(spacing: 6pt, #{[*heading, *details].compact.join(', ')}))\n\n" \
                 "#line(length: 100%, stroke: 1.5pt + rgb(\"#{TYPST_BRAND_COLOR}\"))\n\n#v(0.2em)")
  end

  def typst_cards(cards)
    cells = cards.map do |title, contents|
      "grid.cell(stroke: 0.6pt + rgb(\"#{TYPST_BORDER_COLOR}\"), [" \
        "#block(width: 100%, inset: (x: 8pt, y: 5pt), below: 4pt, fill: rgb(\"#{TYPST_CARD_FILL}\"), " \
        "text(8pt, weight: \"bold\", fill: rgb(\"#{TYPST_BRAND_COLOR}\"), #{typst_text(typst_plain(title).upcase)})) " \
        "#block(width: 100%, inset: (x: 4pt, bottom: 5pt), [#{contents.compact_blank.join("\n\n")}])])"
    end

    typst_markup("#grid(columns: (1fr,) * #{cards.size}, column-gutter: 8pt, #{cells.join(', ')})")
  end

  def typst_form_grid(fields, columns: 2)
    return if fields.empty?

    cells = fields.map do |label, value|
      "block(width: 100%, inset: (x: 4pt, y: 3pt), [#text(7pt, weight: \"bold\", fill: rgb(\"#{TYPST_MUTED_COLOR}\"), " \
        "#{typst_text(typst_plain(label).upcase)}) #linebreak() #{typst_form_value(value)}])"
    end

    typst_markup("#grid(columns: (1fr,) * #{columns}, row-gutter: 5pt, #{cells.join(', ')})")
  end

  def typst_paragraph(value)
    typst_markup("#block(width: 100%, inset: (x: 4pt, y: 2pt), text(9pt, #{typst_text(value.to_s.strip)}))")
  end

  def typst_signatures(labels, columns: 2, width: '100%')
    cells = labels.map do |label, name, svg|
      "block(width: 100%, inset: (top: #{svg.present? ? 4 : 40}pt, x: 8pt), [#{typst_signature_image(svg)}" \
        '#line(length: 100%, stroke: 0.5pt) ' \
        "#{typst_signature_name(name)}" \
        "#align(center, text(8pt, fill: rgb(\"#{TYPST_MUTED_COLOR}\"), #{typst_text(typst_plain(label))}))])"
    end

    typst_markup("#align(center, block(breakable: false, width: #{width}, grid(columns: (1fr,) * #{columns}, gutter: 6pt, #{cells.join(', ')})))")
  end

  def pdf_column(label, width = 'auto', align: :left)
    PdfReport::Column.new(label:, width:, align:)
  end

  def pdf_highlight(label, value)
    PdfReport::Highlight.new(label:, value:)
  end

  private

  def typst_logo
    "image(bytes(#{typst_text(Rails.root.join(TYPST_LOGO_PATH).read)}), format: \"svg\", height: 52pt)"
  end

  def typst_header_line(value, size:, weight: :regular, color: TYPST_MUTED_COLOR)
    "text(#{size}pt, weight: \"#{weight}\", fill: rgb(\"#{color}\"), #{typst_text(typst_plain(value))})"
  end

  def typst_form_value(value)
    return "#v(12pt) #line(length: 100%, stroke: 0.5pt + rgb(\"#{TYPST_MUTED_COLOR}\"))" if value.blank?

    "#text(10pt, #{typst_text(typst_plain(value))})"
  end

  def typst_signature_image(svg)
    return '' if svg.blank?

    "#align(center, image(bytes(#{typst_text(svg)}), format: \"svg\", height: #{TYPST_SIGNATURE_HEIGHT})) "
  end

  def typst_signature_name(name)
    return '' if name.blank?

    "#align(center, text(9pt, weight: \"bold\", #{typst_text(typst_plain(name))}))"
  end
end
