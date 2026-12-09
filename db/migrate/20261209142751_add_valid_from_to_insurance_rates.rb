class AddValidFromToInsuranceRates < ActiveRecord::Migration[8.1]
  def up
    add_column :insurance_rates, :valid_from, :date, null: false, default: -> { 'CURRENT_DATE' }

    execute <<~SQL.squish
      UPDATE insurance_rates ir
      SET valid_from = LEAST(
        (ir.created_at AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')::date,
        COALESCE(
          (SELECT MIN(td.issued_at AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')::date
           FROM atua_transport_documents td WHERE td.tenant_id = ir.tenant_id),
          (ir.created_at AT TIME ZONE 'UTC' AT TIME ZONE 'America/Sao_Paulo')::date
        )
      )
    SQL

    remove_index :insurance_rates, :tenant_id
    add_index :insurance_rates, %i[tenant_id valid_from], unique: true
  end

  def down
    remove_index :insurance_rates, %i[tenant_id valid_from]
    add_index :insurance_rates, :tenant_id, unique: true
    remove_column :insurance_rates, :valid_from
  end
end
