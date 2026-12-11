require 'rails_helper'
require Rails.root.join('db/migrate/20261211200405_add_transport_document_codes_to_atua_expenses')

RSpec.describe AddTransportDocumentCodesToAtuaExpenses do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  let!(:tenant) { create(:tenant) }
  let!(:toll) { create(:atua_expense, tenant:, transport_document_code: 80_512) }
  let!(:rent) { create(:atua_expense, tenant:) }

  before { migration.down }

  after { Atua::Expense.reset_column_information }

  it 'copies the transport document code of every expense into the list of codes' do
    migration.up
    Atua::Expense.reset_column_information

    expect(toll.reload.transport_document_codes).to eq([80_512])
    expect(rent.reload.transport_document_codes).to eq([])
  end
end
