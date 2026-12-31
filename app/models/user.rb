class User < ApplicationRecord
  include Sortable
  include Exportable

  sortable :name

  belongs_to :tenant

  has_many :accesses, dependent: :destroy
  has_many :adjusted_vehicle_stops, class_name: 'VehicleStop', foreign_key: :adjusted_by_id, inverse_of: :adjusted_by, dependent: :nullify
  has_many :created_cargo_shipments, class_name: 'CargoShipment', foreign_key: :created_by_id, inverse_of: :created_by, dependent: :nullify
  has_many :created_export_shipments, class_name: 'ExportShipment', foreign_key: :created_by_id, inverse_of: :created_by, dependent: :nullify
  has_one :whatsapp_device, class_name: 'Whatsapp::Device', dependent: :destroy

  # Módulos do Devise em uso.
  # Disponíveis para o futuro: :lockable, :timeoutable, :omniauthable
  devise :database_authenticatable, :recoverable, :rememberable, :validatable,
         :confirmable, :trackable

  time_based_flag :activated
  time_based_flag :password_change_required

  enum :user_type, %i[owner admin operator tv].index_with(&:to_s), validate: true

  validates :name, presence: true

  scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }
  scope :by_status, ->(status) { status.to_s == 'active' ? activated : not_activated }

  class << self
    def statuses
      {
        I18n.t('users.index.active') => :active,
        I18n.t('users.index.deactivated') => :deactivated,
      }
    end
  end

  def manages_users?
    owner? || admin?
  end

  def active_for_authentication?
    super && activated?
  end

  def inactive_message
    activated? ? super : :deactivated
  end

  def pending_account_confirmation?
    !confirmed? && !confirmation_period_expired?
  end

  def reset_password(new_password, new_password_confirmation)
    self.password_change_required = false if new_password.present?

    super
  end

  private

  def generate_confirmation_token
    if confirmation_token && !confirmation_period_expired?
      @raw_confirmation_token = confirmation_token
    else
      self.confirmation_token = @raw_confirmation_token = unique_confirmation_token
      self.confirmation_sent_at = Time.current.utc
    end
  end

  def unique_confirmation_token
    loop do
      token = SecureRandom.hex
      break token unless self.class.exists?(confirmation_token: token)
    end
  end

  def after_confirmation
    update_column(:confirmation_token, nil)
  end

  # Envia os e-mails do Devise em segundo plano (fila do GoodJob)
  # em vez de enviá-los durante a requisição.
  def send_devise_notification(notification, *)
    devise_mailer.send(notification, self, *).deliver_later
  end
end

# == Schema Information
#
# Table name: users
#
#  id                          :bigint           not null, primary key
#  activated_at                :datetime
#  confirmation_sent_at        :datetime
#  confirmation_token          :string
#  confirmed_at                :datetime
#  current_sign_in_at          :datetime
#  current_sign_in_ip          :inet
#  email                       :string           default(""), not null
#  encrypted_password          :string           default(""), not null
#  last_sign_in_at             :datetime
#  last_sign_in_ip             :inet
#  name                        :string           not null
#  password_change_required_at :datetime
#  phone                       :string
#  remember_created_at         :datetime
#  reset_password_sent_at      :datetime
#  reset_password_token        :string
#  sign_in_count               :integer          default(0), not null
#  unconfirmed_email           :string
#  user_type                   :enum             default("operator"), not null
#  created_at                  :datetime         not null
#  updated_at                  :datetime         not null
#  tenant_id                   :bigint           not null
#
# Indexes
#
#  index_users_on_confirmation_token               (confirmation_token) UNIQUE
#  index_users_on_email                            (email) UNIQUE
#  index_users_on_reset_password_token             (reset_password_token) UNIQUE
#  index_users_on_tenant_id                        (tenant_id)
#  index_users_on_tenant_id_where_owner_user_type  (tenant_id) UNIQUE WHERE (user_type = 'owner'::user_type)
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
