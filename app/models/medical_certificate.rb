class MedicalCertificate < ApplicationRecord
  include SameTenant

  GALLERY_ROOT_KEY = 'medical_certificates'.freeze

  belongs_to :tenant
  belongs_to :employee
  has_many :work_schedule_days, dependent: :nullify
  has_one :gallery_folder, class_name: 'Gallery::Folder', as: :owner, dependent: :destroy
  has_many :attachments, through: :gallery_folder, source: :items

  validates_same_tenant :employee

  def gallery_folder_name
    I18n.t('gallery.folders.medical_certificate', number: id)
  end
end

# == Schema Information
#
# Table name: medical_certificates
#
#  id          :bigint           not null, primary key
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  employee_id :bigint           not null
#  tenant_id   :bigint           not null
#
# Indexes
#
#  index_medical_certificates_on_employee_id  (employee_id)
#  index_medical_certificates_on_tenant_id    (tenant_id)
#
# Foreign Keys
#
#  fk_rails_...  (employee_id => employees.id)
#  fk_rails_...  (tenant_id => tenants.id)
#
