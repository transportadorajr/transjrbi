module Copilot
  class ContactForm < BaseForm
    FORM_ATTRIBUTES = { employee: :employee_id, driver: :driver_code }.freeze

    attribute :name, :string
    attribute :phone, :string
    attribute :profile_type, :string
    attribute :employee_id, :integer
    attribute :driver_code, :integer
    attribute :default_plate, :string
    attribute :active, :boolean, default: true

    enum :profile_type, Contact::PROFILES

    before_validation :normalize_fields

    validates :name, :phone, :profile_type, presence: true
    validate :employee_must_be_available
    validate :driver_must_be_available
    validate :contact_must_be_valid

    attr_accessor :tenant
    attr_writer :contact

    delegate :id, :persisted?, to: :contact

    class << self
      def for_contact(contact)
        form = new(tenant: contact.tenant, name: contact.name, phone: contact.formatted_phone, profile_type: contact.profile_type,
                   employee_id: contact.employee_id, driver_code: contact.driver&.code, default_plate: contact.default_plate,
                   active: contact.activated?)
        form.contact = contact
        form
      end

      def enum_i18n_key
        Contact.model_name.i18n_key
      end
    end

    def contact
      @contact ||= tenant.copilot_contacts.new
    end

    def available_employees
      tenant.employees.activated.or(tenant.employees.where(id: contact.employee_id_in_database)).order(:name)
    end

    def available_drivers
      tenant.atua_vehicles.drivers.order(:driver_name, :driver_code)
    end

    def current_driver
      return @current_driver if defined?(@current_driver)

      @current_driver = Driver.find_by(id: contact.driver_id_in_database)
    end

    def submit
      transaction { contact.save! }
    end

    private

    def normalize_fields
      self.name = name.to_s.squish
      self.phone = phone.to_s.squish
      self.default_plate = default_plate.to_s.squish.upcase.presence
    end

    def employee
      @employee ||= available_employees.find_by(id: employee_id) if employee_id
    end

    def driver
      return if driver_code.nil?
      return current_driver if current_driver&.code == driver_code

      @driver ||= Driver.find_or_initialize_by(tenant:, code: driver_code) if available_drivers.exists?(driver_code:)
    end

    def employee_must_be_available
      errors.add(:employee_id, :invalid) if employee_id && employee.nil?
    end

    def driver_must_be_available
      errors.add(:driver_code, :invalid) if driver_code && driver.nil?
    end

    def contact_must_be_valid
      contact.assign_attributes(name:, phone:, profile_type:, employee:, driver:, default_plate:, activated: active)
      return if contact.valid?

      contact.errors.each do |error|
        attribute = FORM_ATTRIBUTES.fetch(error.attribute, error.attribute)
        errors.add(attribute, error.type, message: error.message) unless errors.include?(attribute)
      end
    end
  end
end
