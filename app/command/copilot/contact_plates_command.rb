module Copilot
  class ContactPlatesCommand
    RECENT_PERIOD = 30.days

    class << self
      def call(contact, plate: nil)
        new(contact, plate:).call
      end
    end

    def initialize(contact, plate: nil)
      @contact = contact
      @plate = Atua::Vehicle.normalize_plate(plate).presence
    end

    def call
      return [plate || contact.default_plate].compact if contact.profile_administrative?

      plate ? driver_plates & [plate] : driver_plates
    end

    private

    attr_reader :contact, :plate

    def driver_plates
      return [] if contact.effective_driver.nil?

      @driver_plates ||= [contact.default_plate || last_document&.plate, last_document&.trailer_plate].compact_blank.uniq
    end

    def last_document
      return @last_document if defined?(@last_document)

      @last_document = contact.transport_documents.where(issued_at: RECENT_PERIOD.ago..)
        .where.not(plate: [nil, '', Atua::MapTransportDocumentsCommand::INTERNATIONAL_PLATE])
        .order(issued_at: :desc, code: :desc).first
    end
  end
end
