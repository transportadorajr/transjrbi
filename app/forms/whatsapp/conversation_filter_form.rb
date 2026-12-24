module Whatsapp
  class ConversationFilterForm < BaseForm
    attribute :search, :string
    attribute :start_date, :date
    attribute :end_date, :date
    attribute :with_error, :boolean

    validate :end_date_must_not_precede_start_date

    private

    def end_date_must_not_precede_start_date
      return unless start_date && end_date && end_date < start_date

      errors.add(:end_date, :before_start_date)
    end
  end
end
