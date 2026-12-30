module CargoShipmentChangeReason
  extend ActiveSupport::Concern

  NOTE_LENGTH = 255

  included do
    attribute :change_reason_type, :string
    attribute :change_reason_note, :string

    with_options if: :change_reason_required? do
      validates :change_reason_type, presence: true
      validates :change_reason_type, inclusion: { in: CargoShipmentVersion.change_reason_types.keys }, allow_blank: true
      validates :change_reason_note, length: { maximum: NOTE_LENGTH }
    end
    validates :change_reason_note, presence: true, if: :change_reason_note_required?
  end

  def change_reason_required?
    cargo_shipment.persisted? && cargo_shipment.overwrites?(shipment_attributes)
  end

  def change_reason_note_required?
    change_reason_required? && change_reason_type == 'other'
  end

  private

  def change_reason
    return { reason_type: nil, reason_note: nil } unless change_reason_required?

    { reason_type: change_reason_type, reason_note: change_reason_note.to_s.squish.presence }
  end
end
