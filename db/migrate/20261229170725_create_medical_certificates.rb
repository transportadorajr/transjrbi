class CreateMedicalCertificates < ActiveRecord::Migration[8.1]
  def change
    create_table :medical_certificates do |t|
      t.references :tenant, null: false, foreign_key: true
      t.references :employee, null: false, foreign_key: true

      t.timestamps
    end
  end
end
