module Copilot
  class Faq < ApplicationRecord
    include Activatable
    include Sortable

    SEARCH_LANGUAGE = 'portuguese'.freeze
    SEARCH_WEIGHTS = { question: 'A', category: 'B', answer: 'C' }.freeze
    PLURAL_ENDING = ['oes\\M', 'ao', 'g'].freeze

    sortable :question
    sortable :category

    belongs_to :tenant

    validates :question, :answer, presence: true

    scope :by_text, ->(text) {
      pattern = sql_function('unaccent', "%#{sanitize_sql_like(text)}%")

      where(%i[question answer].map { |column| sql_function('unaccent', arel_table[column]).matches(pattern) }.reduce(:or))
    }
    scope :by_category, ->(category) { where(category:) }
    scope :search, ->(text) {
      query = search_query(text)

      where(Arel::Nodes::InfixOperation.new('@@', Arel::Nodes::Grouping.new(search_document), query))
        .order(sql_function('ts_rank', search_document, query).desc, :id)
    }

    class << self
      def statuses
        {
          I18n.t('copilot.faqs.status.active') => :active,
          I18n.t('copilot.faqs.status.inactive') => :deactivated,
        }
      end

      def categories
        where.not(category: [nil, '']).distinct.order(:category).pluck(:category)
      end

      def search_document
        SEARCH_WEIGHTS
          .map { |column, weight| sql_function('setweight', search_vector(column), weight) }
          .reduce { |document, vector| Arel::Nodes::InfixOperation.new('||', document, vector) }
      end

      def search_vector(column)
        sql_function('to_tsvector', SEARCH_LANGUAGE, normalized(sql_function('COALESCE', arel_table[column], '')))
      end

      def search_query(text)
        terms = sql_cast(sql_function('plainto_tsquery', SEARCH_LANGUAGE, normalized(text)), 'text')

        sql_cast(sql_function('replace', terms, '&', '|'), 'tsquery')
      end

      def normalized(text)
        sql_function('regexp_replace', sql_function('lower', sql_function('unaccent', text)), *PLURAL_ENDING)
      end

      def sql_cast(node, type)
        sql_function('CAST', node.as(type))
      end

      def sql_function(name, *arguments)
        Arel::Nodes::NamedFunction.new(name, arguments.map { |argument| argument.is_a?(String) ? Arel::Nodes.build_quoted(argument) : argument })
      end
    end
  end
end

# == Schema Information
#
# Table name: copilot_faqs
#
#  id           :bigint           not null, primary key
#  activated_at :datetime
#  answer       :text             not null
#  category     :string
#  question     :text             not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  tenant_id    :bigint           not null
#
# Indexes
#
#  index_copilot_faqs_on_tenant_id  (tenant_id)
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
