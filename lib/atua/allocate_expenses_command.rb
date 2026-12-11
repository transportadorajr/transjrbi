module Atua
  class AllocateExpensesCommand
    SQL = <<~SQL.squish.freeze
      SELECT expenses.id AS expense_id, COALESCE(expenses.total_cents, 0) AS total_cents,
             documents.id AS transport_document_id, COALESCE(documents.freight_cents, 0) AS freight_cents, codes.position
      FROM atua_expenses expenses
      CROSS JOIN LATERAL UNNEST(expenses.transport_document_codes) WITH ORDINALITY AS codes(code, position)
      JOIN atua_transport_documents documents_by_code
        ON documents_by_code.tenant_id = expenses.tenant_id
       AND documents_by_code.code = codes.code
       AND documents_by_code.removed_from_atua_at IS NULL
      JOIN atua_transport_documents documents
        ON documents.id = COALESCE(CASE WHEN expenses.history_code IN (:unloading_history_codes)
                                        THEN documents_by_code.complemented_transport_document_id END,
                                   documents_by_code.id)
      WHERE expenses.tenant_id = :tenant_id
        AND expenses.cost_object_type = :transport_document_type
        AND CARDINALITY(expenses.transport_document_codes) > 1
      UNION ALL
      SELECT expenses.id, COALESCE(expenses.total_cents, 0), expenses.cost_object_id, 0, 1
      FROM atua_expenses expenses
      WHERE expenses.tenant_id = :tenant_id
        AND expenses.cost_object_type = :transport_document_type
        AND expenses.cost_object_id IS NOT NULL
        AND CARDINALITY(expenses.transport_document_codes) <= 1
      ORDER BY expense_id, position
    SQL
    DELETE_BATCH_SIZE = 1_000

    class << self
      def call(tenant)
        new(tenant).call
      end

      def split(total_cents, weights)
        weights = weights.map { |weight| [weight.to_i, 0].max }
        weights = weights.map { 1 } if weights.sum.zero?
        shares = weights.map { |weight| (total_cents * weight).div(weights.sum) }
        largest = weights.index(weights.max)
        shares[largest] += total_cents - shares.sum

        shares
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      wanted = wanted_allocations
      existing = ExpenseAllocation.where(tenant_id: tenant.id).pluck(:id, :expense_id, :transport_document_id, :amount_cents)

      remove(existing.reject { |_id, expense_id, document_id, _cents| wanted.key?([expense_id, document_id]) }.map(&:first))
      save(changed_allocations(wanted, existing))
    end

    private

    attr_reader :tenant

    def wanted_allocations
      rows = Expense.connection.select_all(Expense.sanitize_sql_array([SQL, binds])).to_a

      rows.group_by { |row| row['expense_id'] }.each_with_object({}) do |(expense_id, expense_rows), wanted|
        expense_rows = expense_rows.uniq { |row| row['transport_document_id'] }
        shares = self.class.split(expense_rows.first['total_cents'], expense_rows.pluck('freight_cents'))

        expense_rows.zip(shares).each { |row, cents| wanted[[expense_id, row['transport_document_id']]] = cents }
      end
    end

    def changed_allocations(wanted, existing)
      current = existing.to_h { |_id, expense_id, document_id, cents| [[expense_id, document_id], cents] }

      wanted.reject { |key, cents| current[key] == cents }.map do |(expense_id, transport_document_id), amount_cents|
        { tenant_id: tenant.id, expense_id:, transport_document_id:, amount_cents: }
      end
    end

    def remove(ids)
      ids.each_slice(DELETE_BATCH_SIZE) { |slice| ExpenseAllocation.where(id: slice).delete_all }
    end

    def save(rows)
      return 0 if rows.empty?

      ExpenseAllocation.upsert_all(rows, unique_by: %i[expense_id transport_document_id], update_only: %i[amount_cents])
      rows.size
    end

    def binds
      {
        tenant_id: tenant.id,
        transport_document_type: Expense::ALLOCATION_TYPES['freight'],
        unloading_history_codes: Expense::UNLOADING_HISTORY_CODES,
      }
    end
  end
end
