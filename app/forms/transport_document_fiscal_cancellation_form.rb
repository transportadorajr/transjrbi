class TransportDocumentFiscalCancellationForm < BaseForm
  NOTE_MAX_LENGTH = 255

  attribute :canceled_on, :date
  attribute :note, :string

  attr_accessor :transport_document, :user

  before_validation { self.note = note.to_s.strip }

  validates :canceled_on, presence: true
  validates :note, length: { maximum: NOTE_MAX_LENGTH }
  validate :canceled_on_must_be_possible
  validate :transport_document_must_be_cancelable

  def submit
    TransportDocuments::RecordFiscalCancellationCommand.call(transport_document, canceled_on:, note:, user:)
  end

  private

  def canceled_on_must_be_possible
    return unless canceled_on

    issued_on = transport_document.issued_at&.to_date
    errors.add(:canceled_on, :future) if canceled_on > Date.current
    errors.add(:canceled_on, :before_issue) if issued_on && canceled_on < issued_on
  end

  def transport_document_must_be_cancelable
    errors.add(:base, :not_cancelable) unless transport_document.fiscally_cancelable?
  end
end
