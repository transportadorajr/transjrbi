module Whatsapp
  class Message < ApplicationRecord
    include SameTenant

    RETENTION = 180.days
    CONTENT_KINDS = {
      'conversation' => :text, 'extendedTextMessage' => :text, 'audioMessage' => :audio, 'imageMessage' => :image,
      'videoMessage' => :unsupported, 'ptvMessage' => :unsupported, 'documentMessage' => :unsupported, 'documentWithCaptionMessage' => :unsupported,
      'locationMessage' => :unsupported, 'liveLocationMessage' => :unsupported, 'contactMessage' => :unsupported, 'contactsArrayMessage' => :unsupported
    }.freeze
    ERROR_STATUSES = %i[failed unknown].freeze
    LETTERS = /[[:alpha:]]/
    CONVERSATION_KEY = Arel.sql(<<~'SQL'.squish).freeze
      COALESCE(regexp_replace(NULLIF(whatsapp_messages.phone, ''), '^(55\d{2})([6-9]\d{7})$', '\19\2'), whatsapp_messages.sender)
    SQL

    belongs_to :tenant
    belongs_to :device, optional: true
    belongs_to :evolution_instance, class_name: 'Evolution::Instance', optional: true

    has_one :copilot_message, class_name: 'Copilot::Message', foreign_key: :whatsapp_message_id, inverse_of: :whatsapp_message,
                              dependent: :delete

    enum :direction_type, %i[received sent].index_with(&:to_s), validate: true
    enum :origin_type, %i[system device].index_with(&:to_s), prefix: :origin, validate: { allow_nil: true }
    enum :provider_type, { evolution: 'evolution' }, validate: { allow_nil: true }
    enum :status_type, %i[pending sent failed unknown].index_with(&:to_s), prefix: :status, validate: { allow_nil: true }

    validates :content_type, :sent_at, presence: true
    validates :external_id, :sender, presence: true, if: :received?
    validates :phone, :body, :status_type, presence: true, if: :sent?
    validates_same_tenant :evolution_instance

    scope :expired, -> { where(sent_at: ...RETENTION.ago) }
    scope :by_conversation_key, ->(key) { where(CONVERSATION_KEY.in(Array(key))) }
    scope :by_conversation_key_in, ->(messages) { where(CONVERSATION_KEY.in(messages.select(CONVERSATION_KEY).arel)) }
    scope :by_sent_from, ->(date) { (date = parse_date(date)) ? where(sent_at: date.beginning_of_day..) : all }
    scope :by_sent_until, ->(date) { (date = parse_date(date)) ? where(sent_at: ..date.end_of_day) : all }
    scope :by_search, ->(search) { search.match?(LETTERS) ? by_person_name(search.squish) : by_phone_digits(search) }
    scope :by_person_name, ->(name) {
      contacts = Copilot::Contact.by_name(name).where(Copilot::Contact.arel_table[:tenant_id].eq(arel_table[:tenant_id]))
        .where(Copilot::Contact.arel_table[:phone].eq(CONVERSATION_KEY))

      where(arel_table[:sender_name].matches("%#{sanitize_sql_like(name)}%").or(contacts.arel.exists))
    }
    scope :by_phone_digits, ->(phone) {
      digits = [phone.gsub(/\D/, ''), Copilot::Contact.normalize_phone(phone)].compact_blank.uniq

      digits.any? ? where(CONVERSATION_KEY.matches_any(digits.map { |value| "%#{value}%" })).where.not(phone: [nil, '']) : none
    }
    scope :with_error, -> {
      where(status_type: ERROR_STATUSES).or(where(id: Copilot::Message.where.not(error_message: nil).select(:whatsapp_message_id)))
    }
    scope :latest_by_conversation, -> {
      select(Arel.sql("DISTINCT ON (#{CONVERSATION_KEY}) whatsapp_messages.*")).order(CONVERSATION_KEY, sent_at: :desc, id: :desc)
    }

    class << self
      def parse_date(value)
        Date.iso8601(value.to_s)
      rescue Date::Error
        nil
      end
    end

    def content_kind
      kind = CONTENT_KINDS.fetch(content_type, :ignored)

      kind == :text && body.blank? ? :ignored : kind
    end

    def conversation_key
      Copilot::Contact.normalize_phone("#{Copilot::Contact::INTERNATIONAL_PREFIX}#{phone}") || sender
    end

    def instance
      evolution_instance || Evolution::Instance.default_for(tenant)
    end

    def delivery_error?
      status_failed? || status_unknown?
    end
  end
end

# == Schema Information
#
# Table name: whatsapp_messages
#
#  id                    :bigint           not null, primary key
#  body                  :text
#  content_type          :string           not null
#  direction_type        :enum             default("received"), not null
#  error_message         :text
#  origin_type           :enum
#  phone                 :string
#  provider_type         :enum             default("evolution")
#  sender                :string
#  sender_name           :string
#  sent_at               :datetime         not null
#  status_type           :enum
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  delivery_id           :string
#  device_id             :bigint
#  evolution_instance_id :bigint
#  external_id           :string
#  first_delivery_id     :string
#  tenant_id             :bigint           not null
#
# Indexes
#
#  index_whatsapp_messages_on_delivery_id                      (delivery_id) UNIQUE WHERE (delivery_id IS NOT NULL)
#  index_whatsapp_messages_on_device_id                        (device_id)
#  index_whatsapp_messages_on_evolution_instance_id            (evolution_instance_id)
#  index_whatsapp_messages_on_first_delivery_id                (first_delivery_id)
#  index_whatsapp_messages_on_instance_sender_and_external_id  (tenant_id,evolution_instance_id,sender,external_id) UNIQUE NULLS NOT DISTINCT WHERE ((external_id IS NOT NULL) AND (provider_type = 'evolution'::whatsapp_message_provider_type))
#  index_whatsapp_messages_on_phone                            (phone)
#  index_whatsapp_messages_on_sent_at                          (sent_at)
#  index_whatsapp_messages_on_tenant_id                        (tenant_id)
#  index_whatsapp_messages_on_tenant_sender_and_external_id    (tenant_id,sender,external_id) UNIQUE NULLS NOT DISTINCT WHERE ((external_id IS NOT NULL) AND (provider_type = 'evolution'::whatsapp_message_provider_type))
#
# Foreign Keys
#
#  fk_rails_...  (device_id => whatsapp_devices.id)
#  fk_rails_...  (evolution_instance_id => evolution_instances.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
