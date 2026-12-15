module Docs
  class Page
    ROOT = Rails.root.join('docs', 'usuarios')
    CHANGELOG_DIRECTORY = 'changelog'.freeze
    SECTION_INDEX = 'index'.freeze
    POSITION_PREFIX = /\A\d+-/
    TITLE_LINE = /\A#[ \t]+(.+?)[ \t]*#*[ \t]*\z/

    Section = Data.define(:slug, :title, :pages)

    attr_reader :relative_path, :markdown

    class << self
      def all
        return load_all if Rails.configuration.enable_reloading

        (@all ||= {})[ROOT] ||= load_all
      end

      def find(slug)
        all.find { |page| page.slug == slug }
      end

      def home
        all.find { |page| page.section_slug.nil? }
      end

      def sections
        all.group_by(&:section_slug).map do |section_slug, pages|
          Section.new(slug: section_slug, title: section_title(section_slug), pages: pages.partition(&:section_index?).flatten)
        end
      end

      def slugs
        all.map(&:slug)
      end

      private

      def load_all
        ROOT.glob('**/*.md').reject { |file| changelog?(file) }.sort.map { |file| new(file) }
      end

      def changelog?(file)
        file.relative_path_from(ROOT).each_filename.first == CHANGELOG_DIRECTORY
      end

      def section_title(section_slug)
        return if section_slug.nil?

        find(section_slug)&.title || section_slug.humanize
      end
    end

    def initialize(file)
      @relative_path = file.relative_path_from(ROOT)
      @markdown = file.read(encoding: Encoding::UTF_8)
    end

    def slug
      segments = relative_path.sub_ext('').each_filename.map { |segment| segment.sub(POSITION_PREFIX, '') }
      segments.pop if segments.size > 1 && segments.last == SECTION_INDEX

      segments.join('/')
    end

    def section_slug
      return if relative_path.each_filename.count == 1

      slug.split('/').first
    end

    def section_index?
      relative_path.basename('.md').to_s.sub(POSITION_PREFIX, '') == SECTION_INDEX && section_slug.present?
    end

    def title
      title_line&.match(TITLE_LINE)&.captures&.first || slug.split('/').last.humanize
    end

    def body_html
      Docs::Markdown.render(markdown.lines.reject { |line| line.chomp == title_line }.join)
    end

    def changelog_entries
      Docs::ChangelogEntry.all.select { |entry| entry.pages.include?(slug) }
    end

    private

    def title_line
      markdown.lines.map(&:chomp).find { |line| line.match?(TITLE_LINE) }
    end
  end
end
