module DocsHelper
  DOCS_ALLOWED_TAGS = (Rails::HTML5::SafeListSanitizer.allowed_tags.to_a + %w[table thead tbody tr th td]).freeze
  DOCS_ALLOWED_ATTRIBUTES = %w[href title align].freeze

  def docs_markdown(html)
    content_tag(:div, sanitize(html, tags: DOCS_ALLOWED_TAGS, attributes: DOCS_ALLOWED_ATTRIBUTES), class: 'docs-content')
  end

  def docs_navigation(current_page)
    items = Docs::Page.sections.map do |section|
      section.title ? docs_section_item(section, current_page) : docs_page_items(section.pages, current_page)
    end

    safe_join(items + [docs_changelog_item, docs_back_item])
  end

  def docs_options_menu_item
    return if request.subdomain == Transjrbi::DOCS_SUBDOMAIN

    content_tag(:li) do
      link_to docs_root_url(host: Rails.application.config.x.docs_host), class: 'dropdown-item navbar-dropdown-item' do
        concat content_tag(:span, icon(:book), class: 'dropdown-item-icon')
        concat t('layouts.main.docs')
      end
    end
  end

  def docs_changelog_pages(changelog_entry)
    safe_join(changelog_entry.documented_pages.map { |page| link_to(page.title, docs_page_path(page.slug)) }, ', ')
  end

  def docs_related_pages(changelog_entry)
    return if changelog_entry.documented_pages.empty?

    safe_join([content_tag(:h2, t('docs.changelog_entries.show.related_pages'), class: 'docs-section-title'),
               content_tag(:p, docs_changelog_pages(changelog_entry), class: 'docs-related-pages')])
  end

  def docs_changelog_entry_menu(changelog_entry)
    [Menu.new(name: :show, record: changelog_entry, url: docs_changelog_entry_path(changelog_entry), icon: :eye)]
  end

  private

  def docs_page_items(pages, current_page)
    safe_join(pages.map { |page| docs_nav_item(page.title, docs_page_path(page.slug), :'file-earmark-text', page.slug == current_page&.slug) })
  end

  def docs_section_item(section, current_page)
    active = section.pages.any? { |page| page.slug == current_page&.slug }
    collapse_id = "docs-section-#{section.slug.parameterize}"

    content_tag(:li, class: docs_active_class(active)) do
      concat docs_section_toggle(section, collapse_id, active)
      concat content_tag(:div, docs_section_links(section, current_page), class: ['collapse', ('show' if active)].compact.join(' '), id: collapse_id)
    end
  end

  def docs_section_toggle(section, collapse_id, active)
    link_to "##{collapse_id}", class: ['nav-link sidebar-submenu-toggle', docs_active_class(active)].compact.join(' '),
                               data: { bs_toggle: 'collapse' }, aria: { expanded: active, controls: collapse_id }, role: :button do
      concat icon(:folder2, class: 'sidebar-icon')
      concat content_tag(:p, safe_join([section.title, icon(:'chevron-down', class: ['sidebar-chevron', ('rotated' if active)].compact.join(' '))], ' '))
    end
  end

  def docs_section_links(section, current_page)
    content_tag(:ul, class: 'nav sidebar-subnav') do
      safe_join(section.pages.map { |page| docs_section_link(page, page.slug == current_page&.slug) })
    end
  end

  def docs_section_link(page, active)
    content_tag(:li, class: docs_active_class(active)) do
      link_to docs_page_path(page.slug), class: ['nav-link sidebar-sublink', docs_active_class(active)].compact.join(' ') do
        concat icon(:dot, class: 'sidebar-dot-icon')
        concat content_tag(:p, page.title)
      end
    end
  end

  def docs_changelog_item
    docs_nav_item(t('docs.navigation.changelog'), docs_changelog_entries_path, :megaphone, controller_name == 'changelog_entries')
  end

  def docs_back_item
    docs_nav_item(t('docs.navigation.back_to_system'), root_url(host: Rails.application.config.x.logistics_host), :'box-arrow-left', false)
  end

  def docs_nav_item(title, url, icon_name, active)
    content_tag(:li, class: docs_active_class(active)) do
      link_to url, class: ['nav-link', docs_active_class(active)].compact.join(' ') do
        concat icon(icon_name, class: 'sidebar-icon')
        concat content_tag(:p, title)
      end
    end
  end

  def docs_active_class(active)
    'active' if active
  end
end
