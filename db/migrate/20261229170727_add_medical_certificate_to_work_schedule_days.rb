class AddMedicalCertificateToWorkScheduleDays < ActiveRecord::Migration[8.1]
  def change
    add_reference :work_schedule_days, :medical_certificate, foreign_key: { on_delete: :nullify }
  end
end
