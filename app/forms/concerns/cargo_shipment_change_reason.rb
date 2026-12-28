module CargoShipmentChangeReason
  extend ActiveSupport::Concern

  NOTE_LENGTH = 255

  included do
    attribute :change_reason_type, :string
    attribute :change_reason_note, :string

    before_validation :normalize_change_reason

    validates :change_reason_type, presence: true, if: :change_reason_required?
    validates :change_reason_type, inclusion: { in: CargoShipmentVersion.change_reason_types.keys }, allow_nil: true
    validates :change_reason_note, presence: true, if: :change_reason_note_required?
    validates :change_reason_note, length: { maximum: NOTE_LENGTH }
  end

  def change_reason_note_required?
    change_reason_required? && change_reason_type == 'other'
  end

  private

  def normalize_change_reason
    self.change_reason_type = change_reason_required? ? change_reason_type.presence : nil
    self.change_reason_note = change_reason_required? ? change_reason_note.to_s.squish.presence : nil
  end

  def change_reason
    { reason_type: change_reason_type, reason_note: change_reason_note }
  end
end
