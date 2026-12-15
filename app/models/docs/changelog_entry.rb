module Docs
  class ChangelogEntry
    include ActiveModel::Validations

    ROOT = Docs::Page::ROOT.join(Docs::Page::CHANGELOG_DIRECTORY)
    FILE_NAME = /\A(?<date>\d{4}-\d{2}-\d{2})-[a-z0-9-]+\.md\z/
    FRONT_MATTER = /\A---\s*\n(?<front_matter>.*?)\n---\s*\n(?<body>.*)\z/m

    attr_reader :slug, :title, :date, :pages, :reason, :body

    validates :title, :date, :reason, :body, presence: true
    validate :file_name_format
    validate :date_matches_file_name
    validate :pages_exist

    class << self
      def all
        return load_all if Rails.configuration.enable_reloading

        (@all ||= {})[ROOT] ||= load_all
      end

      def find(slug)
        all.find { |entry| entry.slug == slug }
      end

      private

      def load_all
        ROOT.glob('*.md').map { |file| new(file) }.sort_by { |entry| [entry.date || Date.new, entry.slug] }.reverse
      end
    end

    def initialize(file)
      @file_name = file.basename.to_s
      @slug = file.basename('.md').to_s
      parse(file.read(encoding: Encoding::UTF_8))
    end

    def to_param
      slug
    end

    def body_html
      Docs::Markdown.render(body)
    end

    def reason_html
      Docs::Markdown.render(reason)
    end

    def documented_pages
      pages.filter_map { |page_slug| Docs::Page.find(page_slug) }
    end

    private

    attr_reader :file_name

    def parse(content)
      match = content.match(FRONT_MATTER)
      attributes = match ? YAML.safe_load(match[:front_matter], permitted_classes: [Date]) : {}
      attributes = {} unless attributes.is_a?(Hash)

      @title = attributes['title'].to_s.strip.presence
      @date = attributes['date'] if attributes['date'].is_a?(Date)
      @pages = Array(attributes['pages']).map(&:to_s)
      @reason = attributes['reason'].to_s.strip.presence
      @body = match && match[:body].strip.presence
    rescue Psych::Exception
      @pages = []
    end

    def file_name_format
      errors.add(:base, :invalid_file_name) unless file_name.match?(FILE_NAME)
    end

    def date_matches_file_name
      file_date = file_name.match(FILE_NAME)&.[](:date)
      return if date.nil? || file_date.nil?

      errors.add(:date, :file_name_mismatch) unless date.iso8601 == file_date
    end

    def pages_exist
      missing = pages - Docs::Page.slugs
      errors.add(:pages, :not_found, pages: missing.to_sentence) if missing.any?
    end
  end
end
