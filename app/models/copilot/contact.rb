module Copilot
  class Contact < ApplicationRecord
    include Activatable
    include SameTenant
    include Sortable

    PROFILES = %i[driver administrative].freeze
    COUNTRY_CODE = '55'.freeze
    INTERNATIONAL_PREFIX = '+'.freeze
    NATIONAL_PHONE_LENGTHS = (10..11)
    MOBILE_WITHOUT_NINTH_DIGIT = /\A(55\d{2})([6-9]\d{7})\z/
    BRAZILIAN_PHONE = /\A55(\d{2})(\d{4,5})(\d{4})\z/
    PHONE_FORMAT = /\A(?:55\d{10,11}|(?!55|0)\d{11,15})\z/

    sortable :name

    belongs_to :tenant
    belongs_to :employee, optional: true
    belongs_to :driver, optional: true

    has_many :conversations, dependent: :destroy
    has_many :messages, through: :conversations

    enum :profile_type, PROFILES.index_with(&:to_s), prefix: :profile, validate: true

    normalizes :default_plate, with: ->(plate) { Atua::Vehicle.normalize_plate(plate).presence }

    validates :name, :phone, presence: true
    validates :phone, format: { with: PHONE_FORMAT }, uniqueness: { scope: :tenant_id }, allow_blank: true
    validates_same_tenant :employee, :driver
    validate :driver_profile_must_have_driver, :driver_must_match_employee, if: :activated?

    scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }
    scope :by_profile_type, ->(profile_type) { where(profile_type:) }
    scope :by_phone, ->(phone) { where(phone: normalize_phone(phone)) }

    class << self
      def statuses
        {
          I18n.t('copilot.contacts.status.active') => :active,
          I18n.t('copilot.contacts.status.inactive') => :deactivated,
        }
      end

      def normalize_phone(value)
        digits = value.to_s.gsub(/\D/, '')
        digits = "#{COUNTRY_CODE}#{digits}" if national_phone?(value, digits)

        digits.sub(MOBILE_WITHOUT_NINTH_DIGIT, '\19\2').presence
      end

      private

      def national_phone?(value, digits)
        !value.to_s.strip.start_with?(INTERNATIONAL_PREFIX) && NATIONAL_PHONE_LENGTHS.cover?(digits.size)
      end
    end

    def phone=(value)
      super(self.class.normalize_phone(value))
    end

    def formatted_phone
      return if phone.blank?

      match = BRAZILIAN_PHONE.match(phone)
      match ? "(#{match[1]}) #{match[2]}-#{match[3]}" : "#{INTERNATIONAL_PREFIX}#{phone}"
    end

    def effective_driver
      driver || employee&.driver
    end

    def data_access?
      activated? && employees_activated? && (profile_administrative? || effective_driver.present?)
    end

    def transport_documents
      documents = tenant.atua_transport_documents.active.not_canceled.freights.without_value_complements
      return documents if profile_administrative?

      effective_driver ? documents.by_driver(effective_driver.code) : documents.none
    end

    private

    def employees_activated?
      [employee, driver&.employee].compact.all?(&:activated?)
    end

    def driver_profile_must_have_driver
      errors.add(:driver, :blank) if profile_driver? && effective_driver.nil?
    end

    def driver_must_match_employee
      return unless driver && employee&.driver

      errors.add(:driver, :other_employee) if driver != employee.driver
    end
  end
end

# == Schema Information
#
# Table name: copilot_contacts
#
#  id            :bigint           not null, primary key
#  activated_at  :datetime
#  default_plate :string
#  name          :string           not null
#  phone         :string           not null
#  profile_type  :enum             not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  driver_id     :bigint
#  employee_id   :bigint
#  tenant_id     :bigint           not null
#
# Indexes
#
#  index_copilot_contacts_on_driver_id            (driver_id)
#  index_copilot_contacts_on_employee_id          (employee_id)
#  index_copilot_contacts_on_tenant_id_and_phone  (tenant_id,phone) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (driver_id => drivers.id)
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
