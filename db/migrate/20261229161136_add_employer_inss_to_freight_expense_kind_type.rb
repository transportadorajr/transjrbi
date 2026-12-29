class AddEmployerInssToFreightExpenseKindType < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def up
    add_enum_value :freight_expense_kind_type, 'employer_inss', if_not_exists: true
  end

  def down
    execute "DELETE FROM freight_expenses WHERE kind_type = 'employer_inss'"
  end
end
