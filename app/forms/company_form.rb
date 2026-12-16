class CompanyForm < BaseForm
  attribute :name, :string
  attribute :trade_name, :string
  attribute :legal_id, :string

  before_validation :normalize_fields

  validates :name, :trade_name, :legal_id, presence: true
  validate :legal_id_must_not_be_duplicated

  attr_accessor :tenant

  delegate :id, :persisted?, to: :tenant

  class << self
    def for_tenant(tenant)
      new(tenant:, name: tenant.name, trade_name: tenant.trade_name, legal_id: tenant.legal_id)
    end
  end

  def submit
    tenant.update!(name:, trade_name:, legal_id:)
  end

  private

  def normalize_fields
    self.name = name.to_s.squish
    self.trade_name = trade_name.to_s.squish
    self.legal_id = legal_id.to_s.strip
  end

  def legal_id_must_not_be_duplicated
    return if legal_id.blank? || !Tenant.where(legal_id:).where.not(id: tenant.id).exists?

    errors.add(:legal_id, :taken)
  end
end
