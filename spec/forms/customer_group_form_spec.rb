require 'rails_helper'

RSpec.describe CustomerGroupForm do
  let(:tenant) { create(:tenant) }

  describe '#save' do
    it 'creates an active group with one term per line' do
      form = described_class.new(tenant:, name: '  TERRAFEC ', terms: "2JM\n terrinha  alimentos \n\n2JM", active: '1')

      expect { expect(form.save).to be(true) }.to change(CustomerGroup, :count).by(1)

      customer_group = CustomerGroup.last
      expect(customer_group.tenant).to eq(tenant)
      expect(customer_group.name).to eq('TERRAFEC')
      expect(customer_group.terms).to eq(['2JM', 'terrinha alimentos'])
      expect(customer_group.activated_at).to be_present
    end

    it 'creates an inactive group without terms' do
      form = described_class.new(tenant:, name: 'MOVISTAR', terms: '', active: '0')

      expect(form.save).to be(true)

      customer_group = CustomerGroup.last
      expect(customer_group.terms).to eq([])
      expect(customer_group.activated_at).to be_nil
    end

    it 'rejects a group without a name' do
      form = described_class.new(tenant:, name: ' ')

      expect { expect(form.save).to be_falsey }.not_to change(CustomerGroup, :count)
      expect(form.errors[:name]).to eq(['não pode ficar em branco'])
    end

    it 'rejects a term without letters or numbers' do
      form = described_class.new(tenant:, name: 'TERRAFEC', terms: "TERRAFEC\n- / -")

      expect { expect(form.save).to be_falsey }.not_to change(CustomerGroup, :count)
      expect(form.errors[:terms]).to eq(['devem ter ao menos uma letra ou um número em cada linha'])
    end

    context 'when the name is already taken' do
      let!(:existing_group) { create(:customer_group, tenant:, name: 'TERRAFEC') }

      it 'rejects the duplicated name in the same tenant' do
        form = described_class.new(tenant:, name: 'TERRAFEC')

        expect { expect(form.save).to be_falsey }.not_to change(CustomerGroup, :count)
        expect(form.errors[:name]).to eq(['já está em uso por outro grupo'])
      end

      it 'accepts the name in another tenant' do
        form = described_class.new(tenant: create(:tenant), name: 'TERRAFEC')

        expect { expect(form.save).to be(true) }.to change(CustomerGroup, :count).by(1)
      end
    end
  end

  describe '.for_customer_group' do
    let(:activated_at) { Time.zone.local(2026, 10, 1, 8) }
    let!(:customer_group) { create(:customer_group, tenant:, name: 'TERRAFEC', terms: %w[2JM TERRAFEC], activated_at:) }

    it 'loads the terms one per line' do
      form = described_class.for_customer_group(customer_group)

      expect(form.name).to eq('TERRAFEC')
      expect(form.terms).to eq("2JM\nTERRAFEC")
      expect(form.active).to be(true)
      expect(form.toll_reimbursed).to be(false)
      expect(form.pays_advance_icms).to be(false)
      expect(form.in_export_summary).to be(false)
      expect(form).to be_persisted
    end

    it 'marks the toll of the group as reimbursed' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(toll_reimbursed: '1')

      expect(form.save).to be(true)
      expect(customer_group.reload.toll_reimbursed).to be(true)
      expect(described_class.for_customer_group(customer_group).toll_reimbursed).to be(true)
    end

    it 'marks that the carrier pays the advance ICMS guides of the group and unmarks it' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(pays_advance_icms: '1')

      expect(form.save).to be(true)
      expect(customer_group.reload.pays_advance_icms_at).to be_present
      expect(described_class.for_customer_group(customer_group).pays_advance_icms).to be(true)

      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(pays_advance_icms: '0')

      expect(form.save).to be(true)
      expect(customer_group.reload.pays_advance_icms_at).to be_nil
    end

    it 'puts the group in the export summary and takes it out' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(in_export_summary: '1')

      expect(form.save).to be(true)
      expect(customer_group.reload.in_export_summary_at).to be_present
      expect(described_class.for_customer_group(customer_group).in_export_summary).to be(true)

      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(in_export_summary: '0')

      expect(form.save).to be(true)
      expect(customer_group.reload.in_export_summary_at).to be_nil
    end

    it 'lists the group in the cargo shipments and takes it out' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(in_cargo_shipments: '1')

      expect(form.save).to be(true)
      expect(customer_group.reload.in_cargo_shipments_at).to be_present

      form = described_class.for_customer_group(customer_group)
      expect(form.in_cargo_shipments).to be(true)
      form.assign_attributes(in_cargo_shipments: '0')

      expect(form.save).to be(true)
      expect(customer_group.reload.in_cargo_shipments_at).to be_nil
    end

    it 'classifies the group by city and stops classifying it' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(classified_by_city: '1')

      expect(form.save).to be(true)
      expect(customer_group.reload.classified_by_city_at).to be_present

      form = described_class.for_customer_group(customer_group)
      expect(form.classified_by_city).to be(true)
      form.assign_attributes(classified_by_city: '0')

      expect(form.save).to be(true)
      expect(customer_group.reload.classified_by_city_at).to be_nil
    end

    it 'requires the order number of the group and stops requiring it' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(requires_order_number: '1')

      expect(form.save).to be(true)
      expect(customer_group.reload.requires_order_number_at).to be_present

      form = described_class.for_customer_group(customer_group)
      expect(form.requires_order_number).to be(true)
      form.assign_attributes(requires_order_number: '0')

      expect(form.save).to be(true)
      expect(customer_group.reload.requires_order_number_at).to be_nil
    end

    it 'updates the group keeping its own name available and the activation date' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(terms: "TERRAFEC\nTERRINHA ALIMENTOS", active: '1')

      expect { expect(form.save).to be(true) }.not_to change(CustomerGroup, :count)

      customer_group.reload
      expect(customer_group.name).to eq('TERRAFEC')
      expect(customer_group.terms).to eq(['TERRAFEC', 'TERRINHA ALIMENTOS'])
      expect(customer_group.activated_at).to eq(activated_at)
    end

    it 'deactivates the group' do
      form = described_class.for_customer_group(customer_group)
      form.assign_attributes(active: '0')

      expect(form.save).to be(true)
      expect(customer_group.reload.activated_at).to be_nil
    end
  end
end
