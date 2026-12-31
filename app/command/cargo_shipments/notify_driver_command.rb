module CargoShipments
  class NotifyDriverCommand
    NOTIFIED_ATTRIBUTES = %w[customer_name loading_on origin_city_id destination_city destination_state delivery_on delivery_time sender_name
                             recipient_name unloading_contact_name unloading_contact_phone weight_tons plate trailer_plate notes].freeze

    class << self
      def call(version)
        new(version).call
      end
    end

    def initialize(version)
      @version = version
      @cargo_shipment = version.item
    end

    def call
      return if version.whodunnit.nil? || !cargo_shipment.in_progress? || !Evolution::Instance.ready?(tenant)

      notices.each { |kind, employee| notify(kind, employee) }
    end

    private

    attr_reader :version, :cargo_shipment

    delegate :tenant, :employee, to: :cargo_shipment

    def notices
      return status_notices if version.object_changes.key?('canceled_at')
      return {} if cargo_shipment.canceled?
      return { removed: previous_employee, assigned: employee }.compact if version.object_changes.key?('employee_id')

      changes.any? ? { changed: employee }.compact : {}
    end

    def status_notices
      { (cargo_shipment.canceled? ? :canceled : :reopened) => employee }.compact
    end

    def previous_employee
      tenant.employees.find_by(id: version.object_changes['employee_id'].first)
    end

    def notify(kind, employee)
      text = text_for(kind)

      employee.whatsapp_contacts.each do |contact|
        Whatsapp::SendMessageJob.perform_later(phone: "#{Copilot::Contact::INTERNATIONAL_PREFIX}#{contact.phone}", text:, tenant_id: tenant.id)
      end
    end

    def text_for(kind)
      [
        I18n.t(kind, scope: 'cargo_shipments.driver_notices.titles', tenant: tenant.trade_name),
        (lines_of_changes if kind == :changed),
        (kind.in?(%i[removed canceled]) ? summary : details),
        I18n.t('cargo_shipments.driver_notices.footer'),
      ].compact.join("\n\n")
    end

    def changes
      @changes ||= CargoShipmentHistory.new(cargo_shipment).changes_of(version, only: NOTIFIED_ATTRIBUTES)
    end

    def lines_of_changes
      blank = I18n.t('cargo_shipments.driver_notices.blank')

      changes.map do |row|
        I18n.t('cargo_shipments.driver_notices.change', field: row.field, before: row.before.presence || blank, after: row.after.presence || blank)
      end.join("\n")
    end

    def summary
      lines(customer_name: cargo_shipment.customer_name, loading_on: I18n.l(cargo_shipment.loading_on), origin_city: origin, destination:)
    end

    def details
      [summary, lines(delivery:, sender_name: cargo_shipment.sender_name, recipient_name: cargo_shipment.recipient_name,
                      unloading_contact:, weight_tons: weight, plate: cargo_shipment.plate,
                      trailer_plate: cargo_shipment.trailer_plate, notes: cargo_shipment.notes)].compact_blank.join("\n")
    end

    def lines(**items)
      items.compact_blank.map do |name, value|
        I18n.t('cargo_shipments.driver_notices.line', label: CargoShipment.human_attribute_name(name), value:)
      end.join("\n")
    end

    def origin
      I18n.t('cargo_shipments.city_state', city: cargo_shipment.origin_city.name, state: cargo_shipment.origin_city.state)
    end

    def destination
      [cargo_shipment.destination_city, cargo_shipment.destination_state].compact_blank.join(' - ')
    end

    def delivery
      date = cargo_shipment.delivery_on && I18n.l(cargo_shipment.delivery_on)
      [date, CargoShipment.delivery_time_label(cargo_shipment.delivery_time)].compact.join(' ')
    end

    def unloading_contact
      [cargo_shipment.unloading_contact_name, cargo_shipment.unloading_contact_phone].compact_blank.join(' · ')
    end

    def weight
      cargo_shipment.weight_tons && I18n.t('cargo_shipments.weight', weight: BaseForm.format_decimal(cargo_shipment.weight_tons))
    end
  end
end
