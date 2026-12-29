class TripExpenses
  Item = Data.define(:kind, :record, :transport_document, :posted_on, :amount)
  DUPLICATE_KEY = %i[payee_code document_number total_cents posted_on].freeze

  attr_reader :items, :total

  class << self
    def for(transport_documents, internal:, atua:)
      documents = transport_documents.active.not_canceled
      items = []
      items += freight_expense_items(documents) + toll_items(documents) if internal
      items += expense_items(documents) + complement_credit_items(documents) + complement_transfer_items(documents) if atua

      new(items)
    end

    private

    def freight_expense_items(documents)
      FreightExpense.where(transport_document_id: documents.select(:id))
        .preload(:transport_document, :commission_rule, :tonnage_rate, :insurance_rate, :anticipation_rate, :truck_group)
        .order(:kind_type, :id).map do |freight_expense|
          Item.new(kind: :freight_expense, record: freight_expense, transport_document: freight_expense.transport_document,
                   posted_on: nil, amount: freight_expense.amount)
        end
    end

    def toll_items(documents)
      table = Atua::TransportDocument
      documents.select(table.arel_table[Arel.star], table.discounted_toll.as('discounted_toll_cents')).filter_map do |document|
        cents = document['discounted_toll_cents'].to_i
        next unless cents.positive?

        Item.new(kind: :toll, record: document, transport_document: document, posted_on: nil, amount: Money.from_cents(cents))
      end
    end

    def expense_items(documents)
      expenses = Atua::Expense.arel_table

      Atua::ExpenseAllocation.active.where(transport_document_id: documents.select(:id)).preload(:expense, :transport_document)
        .order(expenses[:posted_at].desc.nulls_last, expenses[:id].desc, :transport_document_id).map do |allocation|
          Item.new(kind: :expense, record: allocation.expense, transport_document: allocation.transport_document,
                   posted_on: allocation.expense.posted_on, amount: allocation.amount)
        end
    end

    def complement_credit_items(documents)
      Atua::TransportDocument.active.not_canceled.where(complemented_transport_document_id: documents.select(:id))
        .preload(:complemented_transport_document).order(:issued_at, :id).map do |complement|
          Item.new(kind: :complement_credit, record: complement, transport_document: complement.complemented_transport_document,
                   posted_on: complement.issued_at&.to_date, amount: complement.complement_credit)
        end
    end

    def complement_transfer_items(documents)
      documents.where.not(complemented_transport_document_id: nil).preload(:complemented_transport_document).order(:issued_at, :id).map do |complement|
        Item.new(kind: :complement_transfer, record: complement, transport_document: complement,
                 posted_on: complement.issued_at&.to_date, amount: complement.complement_transfer)
      end
    end
  end

  def initialize(items)
    @items = items.each_with_index.sort_by { |item, index| [item.transport_document.number, index] }.map(&:first)
    @total = items.sum(Money.from_cents(0), &:amount)
  end

  def duplicate?(item)
    duplicate_groups.any? { |group| group.include?(item) }
  end

  def duplicates_count
    duplicate_groups.sum { |group| group.map { |item| item.record.id }.uniq.size - 1 }
  end

  private

  def duplicate_groups
    @duplicate_groups ||= items.select { |item| item.kind == :expense && item.amount.positive? && item.record.document_number.present? }
      .group_by { |item| item.record.slice(*DUPLICATE_KEY).values }
      .values.select { |group| group.map { |item| item.record.id }.uniq.size > 1 }
  end
end
