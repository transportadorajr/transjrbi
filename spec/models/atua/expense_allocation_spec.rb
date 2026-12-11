require 'rails_helper'

RSpec.describe Atua::ExpenseAllocation do
  let!(:tenant) { create(:tenant) }

  describe 'validations' do
    context 'with the share of a transport document already allocated' do
      let!(:allocation) { create(:atua_expense_allocation, tenant:, expense: create(:atua_expense, tenant:)) }

      it 'rejects a second share of the same expense to the same transport document' do
        duplicate = build(:atua_expense_allocation, tenant:, expense: allocation.expense, transport_document: allocation.transport_document)

        expect(duplicate).not_to be_valid
        expect(duplicate.errors[:transport_document_id]).to eq(['já está em uso'])
      end
    end
  end

  describe 'money' do
    it 'exposes the share as money' do
      expect(build(:atua_expense_allocation, amount_cents: 12_345).amount).to eq(Money.from_cents(12_345))
    end
  end

  describe 'scopes' do
    context 'with shares of active, removed and advance ICMS expenses' do
      let!(:transport_document) { create(:atua_transport_document, tenant:) }
      let!(:toll) { create(:atua_expense_allocation, transport_document:, expense: create(:atua_expense, tenant:)) }
      let!(:removed) do
        create(:atua_expense_allocation, transport_document:, expense: create(:atua_expense, tenant:, removed_from_atua_at: Time.current))
      end
      let!(:guide) { create(:atua_expense_allocation, transport_document:, expense: create(:atua_expense, tenant:, history_code: 503)) }

      it 'keeps only the shares of expenses still in Atua' do
        expect(described_class.active).to contain_exactly(toll, guide)
        expect(described_class.count).to eq(3)
      end

      it 'keeps only the shares of advance ICMS guides' do
        expect(described_class.advance_icms).to eq([guide])
      end
    end
  end

  describe 'deletion' do
    context 'when the expense or the transport document is deleted' do
      let!(:allocation) { create(:atua_expense_allocation, tenant:, expense: create(:atua_expense, tenant:)) }

      it 'deletes the share with the expense' do
        expect { Atua::Expense.where(id: allocation.expense_id).delete_all }.to change(described_class, :count).by(-1)
      end

      it 'deletes the share with the transport document' do
        expect { Atua::TransportDocument.where(id: allocation.transport_document_id).delete_all }.to change(described_class, :count).by(-1)
      end
    end
  end
end
