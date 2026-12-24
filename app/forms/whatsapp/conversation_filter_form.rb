module Whatsapp
  class ConversationFilterForm < BaseForm
    attribute :search, :string
    attribute :start_date, :date
    attribute :end_date, :date
    attribute :with_error, :boolean

    validate :end_date_must_not_precede_start_date

    def search=(value)
      super(value.to_s.squish.presence)
    end

    def period
      return if start_date.nil? && end_date.nil?

      start_date&.beginning_of_day..end_date&.end_of_day
    end

    private

    def end_date_must_not_precede_start_date
      return unless start_date && end_date && end_date < start_date

      errors.add(:end_date, :before_start_date)
    end
  end
end
