FactoryBot.define do
  factory :atua_expense_allocation, class: 'Atua::ExpenseAllocation' do
    expense factory: :atua_expense
    tenant { expense.tenant }
    transport_document { association :atua_transport_document, tenant: }
    amount_cents { expense.total_cents }
  end
end
