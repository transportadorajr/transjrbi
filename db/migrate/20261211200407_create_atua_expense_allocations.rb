class CreateAtuaExpenseAllocations < ActiveRecord::Migration[8.1]
  def up
    create_table :atua_expense_allocations do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.references :expense, null: false, foreign_key: { to_table: :atua_expenses, on_delete: :cascade }, index: false
      t.references :transport_document, null: false, foreign_key: { to_table: :atua_transport_documents, on_delete: :cascade }
      t.bigint :amount_cents, null: false

      t.timestamps
    end

    add_index :atua_expense_allocations, %i[expense_id transport_document_id], unique: true
    add_index :atua_expense_allocations, :tenant_id

    execute <<~SQL.squish
      INSERT INTO atua_expense_allocations (tenant_id, expense_id, transport_document_id, amount_cents, created_at, updated_at)
      SELECT tenant_id, id, cost_object_id, COALESCE(total_cents, 0), NOW(), NOW()
      FROM atua_expenses
      WHERE cost_object_type = 'Atua::TransportDocument' AND cost_object_id IS NOT NULL
    SQL
  end

  def down
    drop_table :atua_expense_allocations
  end
end
