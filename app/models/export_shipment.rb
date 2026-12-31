class ExportShipment < ApplicationRecord
  include Sortable
  include Exportable
  include SameTenant

  SENDERS = %i[arcelor usiminas].freeze
  COUNTRIES = { argentina: %w[acindar_tablada acindar_mercedes ferrosider], paraguay: %w[aceros_py ferropar_py] }.freeze
  RECIPIENTS = COUNTRIES.values.flatten.map(&:to_sym).freeze
  PRODUCTS = %i[wire_rod coil rebar palletized_wire angle_bar].freeze
  STATUSES = %i[at_terminal departed canceled].freeze
  FREIGHT_COLUMNS = %w[freight_cents].freeze

  export_field(:employee) { |shipment| shipment.employee&.name }
  export_field(:created_by) { |shipment| shipment.created_by&.name }
  export_field(:origin) { I18n.t('export_shipments.origin') }
  export_field(:country, &:country_name)
  export_field(:status, &:status_name)

  sortable :arrived_on, -> { arel_table[:arrived_on] }
  sortable :departed_on, -> { arel_table[:departed_on] }
  sortable :sender, -> { enum_text(:sender_type) }
  sortable :recipient, -> { enum_text(:recipient_type) }

  belongs_to :tenant
  belongs_to :employee, optional: true, inverse_of: :export_shipments
  belongs_to :created_by, class_name: 'User', optional: true, inverse_of: :created_export_shipments

  time_based_flag :canceled, scheduled: false

  enum :sender_type, SENDERS.index_with(&:to_s), prefix: :sender, validate: true
  enum :recipient_type, RECIPIENTS.index_with(&:to_s), prefix: :recipient, validate: true
  enum :product_type, PRODUCTS.index_with(&:to_s), prefix: :product, validate: true

  monetize :argentine_toll_cents, :customs_cost_cents, :freight_cents, allow_nil: true, numericality: { greater_than_or_equal_to: 0 }

  validates :arrived_on, presence: true
  validates :weight_tons, numericality: { greater_than: 0 }
  validates :plate, :trailer_plate, format: { with: CargoShipment::PLATE_FORMAT }, allow_nil: true
  validates :argentine_toll_cents, absence: true, unless: :argentina?
  validates_same_tenant :employee, :created_by
  validate :departed_on_must_not_precede_arrived_on

  scope :arrived_from, ->(date) { (date = CargoShipment.parse_date(date)) ? where(arrived_on: date..) : all }
  scope :arrived_until, ->(date) { (date = CargoShipment.parse_date(date)) ? where(arrived_on: ..date) : all }
  scope :by_sender, ->(sender) { sender_types.key?(sender) ? where(sender_type: sender) : all }
  scope :by_recipient, ->(recipient) { recipient_types.key?(recipient) ? where(recipient_type: recipient) : all }
  scope :by_product, ->(product) { product_types.key?(product) ? where(product_type: product) : all }
  scope :by_country, ->(country) { COUNTRIES.key?(country.to_s.to_sym) ? where(recipient_type: COUNTRIES[country.to_s.to_sym]) : all }
  scope :departed, -> { not_canceled.where(departed_on: ..Date.current) }
  scope :at_terminal, -> { not_canceled.where(departed_on: nil).or(not_canceled.where(departed_on: Date.current.next_day..)) }
  scope :by_status, ->(status) { STATUSES.include?(status.to_s.to_sym) ? public_send(status) : all }

  class << self
    def statuses
      STATUSES.index_by { |status| I18n.t(status, scope: 'export_shipments.statuses') }
    end

    def countries
      COUNTRIES.keys.index_by { |country| I18n.t(country, scope: 'export_shipments.countries') }
    end

    def country_of(recipient)
      COUNTRIES.find { |_, recipients| recipients.include?(recipient.to_s) }&.first
    end

    private

    def enum_text(column)
      Arel::Nodes::NamedFunction.new('CAST', [arel_table[column].as('text')])
    end
  end

  def country
    self.class.country_of(recipient_type)
  end

  def country_name
    I18n.t(country, scope: 'export_shipments.countries')
  end

  def argentina?
    country == :argentina
  end

  def status
    if canceled? then :canceled
    elsif departed_on&.<=(Date.current) then :departed
    else :at_terminal
    end
  end

  def status_name
    I18n.t(status, scope: 'export_shipments.statuses')
  end

  def validate_cancel
    if canceled?
      errors.add(:base, :already_canceled, message: I18n.t('export_shipments.errors.already_canceled'))
      return
    end

    update!(canceled: true)
  end

  def validate_reopen
    unless canceled?
      errors.add(:base, :not_canceled, message: I18n.t('export_shipments.errors.not_canceled'))
      return
    end

    update!(canceled: false)
  end

  private

  def departed_on_must_not_precede_arrived_on
    return if departed_on.nil? || arrived_on.nil? || departed_on >= arrived_on

    errors.add(:departed_on, :before_arrived_on)
  end
end

# == Schema Information
#
# Table name: export_shipments
#
#  id                       :bigint           not null, primary key
#  argentine_toll_cents     :bigint
#  arrived_on               :date             not null
#  canceled_at              :datetime
#  customs_cost_cents       :bigint
#  departed_on              :date
#  freight_cents            :bigint
#  national_invoice_numbers :string           default([]), not null, is an Array
#  plate                    :string
#  product_type             :enum             not null
#  recipient_type           :enum             not null
#  sender_type              :enum             not null
#  trailer_plate            :string
#  weight_tons              :decimal(10, 3)   not null
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  created_by_id            :bigint
#  employee_id              :bigint
#  tenant_id                :bigint           not null
#
# Indexes
#
#  index_export_shipments_on_created_by_id             (created_by_id)
#  index_export_shipments_on_employee_id               (employee_id)
#  index_export_shipments_on_tenant_id                 (tenant_id)
#  index_export_shipments_on_tenant_id_and_arrived_on  (tenant_id,arrived_on)
#
# Foreign Keys
#
#  fk_rails_...  (created_by_id => users.id)
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
