class Tenant < ApplicationRecord
  include Sortable

  self.ignored_columns += %w[atua_url atua_device_token atua_device_hash]

  sortable :name
  sortable :trade_name

  has_many :users, dependent: :restrict_with_error
  has_one :owner, -> { owner }, class_name: 'User', inverse_of: false, dependent: nil
  has_many :accesses, dependent: :restrict_with_error
  has_many :atua_imports, class_name: 'Atua::Import', dependent: :destroy
  has_many :atua_device_registrations, class_name: 'Atua::DeviceRegistration', dependent: :destroy
  has_many :copilot_messages, class_name: 'Copilot::Message', dependent: :delete_all
  has_many :copilot_conversations, class_name: 'Copilot::Conversation', dependent: :delete_all
  has_many :copilot_contacts, class_name: 'Copilot::Contact', dependent: :delete_all
  has_many :copilot_faqs, class_name: 'Copilot::Faq', dependent: :delete_all
  has_many :whatsapp_messages, class_name: 'Whatsapp::Message', dependent: :delete_all
  has_many :whatsapp_devices, class_name: 'Whatsapp::Device', dependent: :destroy
  has_one :atua_account, class_name: 'Atua::Account', dependent: :destroy
  has_one :atua_session, class_name: 'Atua::Session', dependent: :destroy
  has_one :r2_account, class_name: 'R2::Account', dependent: :destroy
  has_one :tomtom_account, class_name: 'Tomtom::Account', dependent: :destroy
  has_many :evolution_instances, class_name: 'Evolution::Instance', dependent: :delete_all
  has_one :evolution_account, class_name: 'Evolution::Account', dependent: :destroy
  has_one :open_ai_account, class_name: 'OpenAi::Account', dependent: :destroy
  has_many :gallery_items, class_name: 'Gallery::Item', dependent: :delete_all
  has_many :gallery_folders, class_name: 'Gallery::Folder', dependent: :delete_all
  has_many :freight_expenses, dependent: :delete_all
  has_many :commission_rules, dependent: :delete_all
  has_many :freight_splits, dependent: :delete_all
  has_many :freight_split_rules, dependent: :delete_all
  has_many :cargo_shipments, dependent: :delete_all
  has_many :export_shipments, dependent: :delete_all
  has_many :vehicle_positions, dependent: :delete_all
  has_many :vehicle_stops, dependent: :delete_all
  has_many :export_shortcuts, dependent: :delete_all
  has_many :export_plants, dependent: :delete_all
  has_many :tonnage_rates, dependent: :delete_all
  has_many :insurance_rates, dependent: :delete_all
  has_many :anticipation_rates, dependent: :delete_all
  has_one :own_fleet, dependent: :delete
  has_many :atua_expense_allocations, class_name: 'Atua::ExpenseAllocation', dependent: :delete_all
  has_many :atua_transport_documents, class_name: 'Atua::TransportDocument', dependent: :delete_all
  has_many :atua_transport_document_manifests, class_name: 'Atua::TransportDocumentManifest', dependent: :delete_all
  has_many :atua_manifests, class_name: 'Atua::Manifest', dependent: :delete_all
  has_many :atua_manifest_documents, class_name: 'Atua::ManifestDocument', dependent: :delete_all
  has_many :atua_expenses, class_name: 'Atua::Expense', dependent: :delete_all
  has_many :atua_toll_vouchers, class_name: 'Atua::TollVoucher', dependent: :delete_all
  has_many :atua_customers, class_name: 'Atua::Customer', dependent: :delete_all
  has_many :atua_vehicles, class_name: 'Atua::Vehicle', dependent: :delete_all
  has_many :empty_legs, dependent: :delete_all
  has_many :empty_leg_reviews, dependent: :delete_all
  has_many :customer_groups, dependent: :delete_all
  has_many :product_groups, dependent: :delete_all
  has_many :macro_regions, dependent: :delete_all
  has_many :cities, dependent: :delete_all
  has_many :truck_groups, dependent: :delete_all
  has_many :excluded_issuers, dependent: :delete_all
  has_many :route_distances, dependent: :delete_all
  has_many :excluded_drivers, dependent: :delete_all
  has_many :drivers, dependent: :delete_all
  has_many :holidays, dependent: :delete_all
  has_many :revenue_projection_daily_totals, class_name: 'RevenueProjection::DailyTotal', dependent: :delete_all
  has_many :revenue_projection_day_forecasts, class_name: 'RevenueProjection::DayForecast', dependent: :delete_all
  has_many :revenue_projection_factors, class_name: 'RevenueProjection::Factor', dependent: :delete_all
  has_many :revenue_projection_month_factors, class_name: 'RevenueProjection::MonthFactor', dependent: :delete_all
  has_many :revenue_projection_snapshots, class_name: 'RevenueProjection::Snapshot', dependent: :delete_all
  has_many :revenue_projection_day_notes, class_name: 'RevenueProjection::DayNote', dependent: :delete_all
  has_many :revenue_goals, dependent: :delete_all
  has_many :maintenance_part_movements, dependent: :delete_all
  has_many :maintenance_orders, dependent: :destroy
  has_many :vehicle_component_changes, dependent: :delete_all
  has_many :workshop_employees, dependent: :delete_all
  has_many :suppliers, dependent: :delete_all
  has_many :maintenance_parts, dependent: :delete_all
  has_many :maintenance_services, dependent: :delete_all
  has_many :work_schedule_days, dependent: :delete_all
  has_many :medical_certificates, dependent: :delete_all
  has_many :vacations, dependent: :delete_all
  has_many :time_cards, dependent: :delete_all
  has_many :risk_assessments, dependent: :delete_all
  has_many :disciplinary_actions, dependent: :delete_all
  has_many :life_insurances, dependent: :delete_all
  has_many :life_insurance_policies, dependent: :delete_all
  has_many :emergency_contacts, dependent: :delete_all
  has_many :employees, dependent: :delete_all
  has_many :job_positions, dependent: :delete_all

  validates :name, :legal_id, :trade_name, presence: true
  validates :legal_id, uniqueness: true

  scope :by_name, ->(name) {
    term = "%#{sanitize_sql_like(name)}%"
    where(arel_table[:name].matches(term).or(arel_table[:trade_name].matches(term)))
  }

  def billable_freights
    atua_transport_documents.freights.without_issuers(excluded_issuers.activated.select(:code))
  end

  def last_synced_at
    atua_imports.succeeded.maximum(:finished_at)
  end

  def last_synced_at_of(report_types)
    finished_at = atua_imports.succeeded.where(report_type: report_types).group(:report_type).maximum(:finished_at)

    finished_at.values.min if finished_at.size == report_types.size
  end
end

# == Schema Information
#
# Table name: tenants
#
#  id         :bigint           not null, primary key
#  name       :string           not null
#  trade_name :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  legal_id   :string           not null
#
# Indexes
#
#  index_tenants_on_legal_id  (legal_id) UNIQUE
#
