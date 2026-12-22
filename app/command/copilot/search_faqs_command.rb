module Copilot
  class SearchFaqsCommand
    LIMIT = 3

    class << self
      def call(contact, question: nil)
        new(contact, question:).call
      end
    end

    def initialize(contact, question: nil)
      @contact = contact
      @question = question.to_s.squish
    end

    def call
      return { status: :missing_filter } if question.empty?
      return { status: :not_found } if faqs.empty?

      { status: :ok, faqs: faqs.map { |faq| { question: faq.question, answer: faq.answer, category: faq.category } } }
    end

    private

    attr_reader :contact, :question

    def faqs
      @faqs ||= contact.tenant.copilot_faqs.activated.search(question).limit(LIMIT).to_a
    end
  end
end
