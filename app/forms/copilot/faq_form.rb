module Copilot
  class FaqForm < BaseForm
    attribute :question, :string
    attribute :answer, :string
    attribute :category, :string
    attribute :active, :boolean, default: true

    before_validation :normalize_fields

    validates :question, :answer, presence: true

    attr_accessor :tenant
    attr_writer :faq

    delegate :id, :persisted?, to: :faq

    class << self
      def for_faq(faq)
        form = new(tenant: faq.tenant, question: faq.question, answer: faq.answer, category: faq.category, active: faq.activated?)
        form.faq = faq
        form
      end
    end

    def faq
      @faq ||= tenant.copilot_faqs.new
    end

    def categories
      tenant.copilot_faqs.categories
    end

    def submit
      faq.update!(question:, answer:, category:, activated: active)
    end

    private

    def normalize_fields
      self.question = question.to_s.squish
      self.answer = answer.to_s.gsub(/\r\n?/, "\n").strip
      self.category = category.to_s.squish.presence
    end
  end
end
