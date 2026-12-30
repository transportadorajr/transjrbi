require 'rails_helper'
require Rails.root.join('db/migrate/20261229220147_mark_cargo_shipment_employees')

RSpec.describe MarkCargoShipmentEmployees do
  subject(:migration) { described_class.new.tap { |instance| instance.verbose = false } }

  context 'with the employees that take care of the shipments' do
    let!(:tenant) { create(:tenant) }
    let!(:marked_at) { Time.zone.local(2026, 11, 1, 8) }
    let!(:jorge) { create(:employee, tenant:, name: 'JORGE ZENOLDO SANTOS KOVALESKI', legal_id: nil) }
    let!(:danielle) { create(:employee, tenant:, name: 'DANIELLE CRISTINE SAMPAIO VIEIRA', legal_id: nil) }
    let!(:namesake) { create(:employee, tenant:, name: 'JORGE DA SILVA', legal_id: nil) }
    let!(:marked) { create(:employee, tenant:, name: 'BARBARA VICTORIA CORREIA', legal_id: nil, in_cargo_shipments_at: marked_at) }

    it 'marks only them, even with the full name, and keeps the date of an employee already marked' do
      2.times { migration.up }

      expect(tenant.employees.in_cargo_shipments).to contain_exactly(jorge, danielle, marked)
      expect(namesake.reload).not_to be_in_cargo_shipments
      expect(marked.reload.in_cargo_shipments_at).to eq(marked_at)
    end
  end
end
