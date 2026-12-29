class MedicalCertificateAttachmentForm < GalleryAttachmentForm
  ALLOWED_CONTENT_TYPES = %w[image/jpeg application/pdf].freeze
  ACCEPT = '.pdf,.jpg,.jpeg,application/pdf,image/jpeg'.freeze
  MAX_FILE_SIZE = 20.megabytes
  MAX_FILES = 5

  attr_accessor :tenant, :work_schedule_day, :medical_certificate

  validate :day_must_be_a_medical_certificate, if: :work_schedule_day

  private

  def owner
    @owner ||= medical_certificate || MedicalCertificates::FindOrCreateCommand.call(work_schedule_day)
  end

  def storage_tenant
    tenant
  end

  def stored_files_count
    work_schedule_day&.medical_certificate&.attachments&.count.to_i
  end

  def day_must_be_a_medical_certificate
    return if work_schedule_day.medical_certificate?

    errors.add(:base, :not_attachable)
  end
end
