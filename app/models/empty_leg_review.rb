class EmptyLegReview < ApplicationRecord
  include SameTenant

  DECISIONS = %i[confirmed disregarded].freeze
  REASON_MAX_LENGTH = 500

  belongs_to :tenant
  belongs_to :user, optional: true
  with_options class_name: 'Atua::Manifest', primary_key: %i[tenant_id code], optional: true, inverse_of: false do
    belongs_to :next_manifest, foreign_key: %i[tenant_id next_manifest_code]
    belongs_to :previous_manifest, foreign_key: %i[tenant_id previous_manifest_code]
  end

  enum :decision_type, DECISIONS.index_with(&:to_s), validate: true

  validates :next_manifest_code, presence: true
  validates :reason, presence: true, length: { maximum: REASON_MAX_LENGTH }

  validates_same_tenant :user

  scope :recent_first, -> { order(id: :desc) }
end

# == Schema Information
#
# Table name: empty_leg_reviews
#
#  id                     :bigint           not null, primary key
#  decision_type          :enum             not null
#  next_manifest_code     :bigint           not null
#  previous_manifest_code :bigint
#  reason                 :text             not null
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  tenant_id              :bigint           not null
#  user_id                :bigint
#
# Indexes
#
#  index_empty_leg_reviews_on_tenant_id_and_next_manifest_code  (tenant_id,next_manifest_code)
#  index_empty_leg_reviews_on_user_id                           (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (user_id => users.id) ON DELETE => nullify
#
