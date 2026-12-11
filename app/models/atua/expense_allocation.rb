module Atua
  class ExpenseAllocation < ApplicationRecord
    belongs_to :tenant
    belongs_to :expense, class_name: 'Atua::Expense', inverse_of: :allocations
    belongs_to :transport_document, class_name: 'Atua::TransportDocument', inverse_of: :expense_allocations

    monetize :amount_cents

    validates :transport_document_id, uniqueness: { scope: :expense_id }

    scope :active, -> { joins(:expense).merge(Expense.active) }
    scope :advance_icms, -> { joins(:expense).merge(Expense.advance_icms) }
  end
end

# == Schema Information
#
# Table name: atua_expense_allocations
#
#  id                    :bigint           not null, primary key
#  amount_cents          :bigint           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  expense_id            :bigint           not null
#  tenant_id             :bigint           not null
#  transport_document_id :bigint           not null
#
# Indexes
#
#  idx_on_expense_id_transport_document_id_0193e96224       (expense_id,transport_document_id) UNIQUE
#  index_atua_expense_allocations_on_tenant_id              (tenant_id)
#  index_atua_expense_allocations_on_transport_document_id  (transport_document_id)
#
# Foreign Keys
#
#  fk_rails_...  (expense_id => atua_expenses.id) ON DELETE => cascade
#  fk_rails_...  (tenant_id => tenants.id)
#  fk_rails_...  (transport_document_id => atua_transport_documents.id) ON DELETE => cascade
#
