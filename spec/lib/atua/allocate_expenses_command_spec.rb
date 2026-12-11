require 'rails_helper'

RSpec.describe Atua::AllocateExpensesCommand do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }

  def allocations_of(expense)
    expense.allocations.reload.order(:transport_document_id).pluck(:transport_document_id, :amount_cents)
  end

  describe '.split' do
    it 'splits the total in proportion to the weights, giving the rounding cents to the largest weight' do
      expect(described_class.split(100_000, [200_000, 100_000])).to eq([66_667, 33_333])
    end

    it 'splits the total in equal parts when no weight is positive' do
      expect(described_class.split(1_000, [0, 0, -5])).to eq([334, 333, 333])
    end

    it 'keeps the whole total when there is a single weight' do
      expect(described_class.split(-725, [0])).to eq([-725])
    end

    it 'never loses a cent on a negative total' do
      expect(described_class.split(-100_001, [1, 1]).sum).to eq(-100_001)
    end
  end

  describe '.call' do
    context 'with an expense linked to a single freight' do
      let!(:freight) { create(:atua_transport_document, tenant:, code: 80_511) }
      let!(:toll) { create(:atua_expense, tenant:, total_cents: 725_000, transport_document_code: 80_511) }

      before { toll.update_columns(cost_object_type: 'Atua::TransportDocument', cost_object_id: freight.id) }

      it 'allocates the whole total to the freight' do
        described_class.call(tenant)

        expect(allocations_of(toll)).to eq([[freight.id, 725_000]])
      end
    end

    context 'with an expense apportioned to several freights' do
      let!(:first_freight) { create(:atua_transport_document, tenant:, code: 80_511, freight_cents: 200_000) }
      let!(:second_freight) { create(:atua_transport_document, tenant:, code: 80_512, freight_cents: 100_000) }
      let!(:toll) do
        create(:atua_expense, tenant:, total_cents: 100_000, transport_document_code: 80_511, transport_document_codes: [80_511, 80_512])
      end

      before { toll.update_columns(cost_object_type: 'Atua::TransportDocument', cost_object_id: first_freight.id) }

      it 'apportions the total in proportion to the freight of each transport document' do
        expect(described_class.call(tenant)).to eq(2)

        expect(allocations_of(toll)).to eq([[first_freight.id, 66_667], [second_freight.id, 33_333]])
      end

      it 'does not touch the allocations again when nothing changed' do
        described_class.call(tenant)

        expect { expect(described_class.call(tenant)).to eq(0) }.not_to(change { Atua::ExpenseAllocation.order(:id).pluck(:id, :updated_at) })
      end

      it 'recalculates the shares when the total of the expense changes' do
        described_class.call(tenant)
        toll.update_columns(total_cents: 30_000)

        described_class.call(tenant)

        expect(allocations_of(toll)).to eq([[first_freight.id, 20_000], [second_freight.id, 10_000]])
      end

      it 'drops the share of a freight removed from Atua and gives the whole total to the others' do
        described_class.call(tenant)
        second_freight.update!(removed_from_atua_at: Time.current)

        described_class.call(tenant)

        expect(allocations_of(toll)).to eq([[first_freight.id, 100_000]])
      end
    end

    context 'when none of the freights of an apportioned expense has a freight value' do
      let!(:first_freight) { create(:atua_transport_document, tenant:, code: 80_511, freight_cents: 0) }
      let!(:second_freight) { create(:atua_transport_document, tenant:, code: 80_512, freight_cents: nil) }
      let!(:toll) do
        create(:atua_expense, tenant:, total_cents: 1_001, transport_document_code: 80_511, transport_document_codes: [80_511, 80_512])
      end

      before { toll.update_columns(cost_object_type: 'Atua::TransportDocument', cost_object_id: first_freight.id) }

      it 'splits the total in equal parts' do
        described_class.call(tenant)

        expect(allocations_of(toll)).to eq([[first_freight.id, 501], [second_freight.id, 500]])
      end
    end

    context 'with an unloading expense apportioned to a value complement and its original freight' do
      let!(:original) { create(:atua_transport_document, tenant:, code: 80_511, number: '67991', freight_cents: 100_000) }
      let!(:complement) do
        create(:atua_transport_document, tenant:, code: 80_512, number: '68005', issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT,
                                         complemented_number: '67991', complemented_transport_document: original)
      end
      let!(:unload) do
        create(:atua_expense, tenant:, history_code: 72, total_cents: 50_000, transport_document_code: 80_511, transport_document_codes: [80_511, 80_512])
      end

      before { unload.update_columns(cost_object_type: 'Atua::TransportDocument', cost_object_id: original.id) }

      it 'allocates the whole unloading to the complemented freight' do
        described_class.call(tenant)

        expect(allocations_of(unload)).to eq([[original.id, 50_000]])
      end
    end

    context 'when an expense is no longer linked to a freight' do
      let!(:truck) { create(:atua_vehicle, tenant:, plate: 'EXU0F72') }
      let!(:freight) { create(:atua_transport_document, tenant:, code: 80_511) }
      let!(:tire) { create(:atua_expense, tenant:, plate: 'EXU0F72', cost_object: freight) }

      before { tire.update_columns(cost_object_type: 'Atua::Vehicle', cost_object_id: truck.id) }

      it 'removes its allocations' do
        described_class.call(tenant)

        expect(allocations_of(tire)).to be_empty
      end
    end

    context 'with records of another tenant' do
      let!(:stranger_freight) { create(:atua_transport_document, tenant: other_tenant, code: 80_511) }
      let!(:stranger) { create(:atua_expense, tenant: other_tenant, total_cents: 1_000, cost_object: stranger_freight) }

      before { stranger.allocations.update_all(amount_cents: 1) }

      it 'leaves the allocations of the other tenant untouched' do
        described_class.call(tenant)

        expect(allocations_of(stranger)).to eq([[stranger_freight.id, 1]])
      end
    end
  end
end
