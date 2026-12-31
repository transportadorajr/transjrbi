require 'rails_helper'

RSpec.describe MaintenanceOrderPartForm do
  let(:tenant) { create(:tenant) }
  let!(:maintenance_order) { create(:maintenance_order, tenant:) }

  describe '#suggest_catalog_values' do
    let!(:lining) { create(:maintenance_part, tenant:, code: 'LF-123', description: 'LONA DE FREIO', unit: 'UN', unit_price_cents: 8_500) }
    let!(:bolt) { create(:maintenance_part, tenant:, code: nil, description: 'PARAFUSO', unit: nil, unit_price_cents: 0) }
    let!(:inactive) { create(:maintenance_part, tenant:, description: 'LONA ANTIGA', active: false) }
    let!(:stranger) { create(:maintenance_part, description: 'LONA DE OUTRA') }
    let(:typed) { { code: 'X-1', description: 'OUTRA', unit: 'KG', unit_price: '90,00' } }

    def suggested(maintenance_part_id)
      form = described_class.new(maintenance_order:, maintenance_part_id:, **typed)
      form.suggest_catalog_values
      form.attributes.symbolize_keys.slice(*described_class::CATALOG_ATTRIBUTES)
    end

    it 'replaces the values with the ones of the chosen part' do
      expect(suggested(lining.id)).to eq(code: 'LF-123', description: 'LONA DE FREIO', unit: 'UN', unit_price: '85,00')
    end

    it 'keeps the values the part does not have' do
      expect(suggested(bolt.id)).to eq(code: 'X-1', description: 'PARAFUSO', unit: 'KG', unit_price: '0,00')
    end

    it 'keeps every value without a part, with an inactive one or with one of another tenant' do
      expect([nil, inactive.id, stranger.id].map { |id| suggested(id) }).to all(eq(typed))
    end

    context 'when an inactive part is already used on the item' do
      let!(:part) { create(:maintenance_order_part, maintenance_order:, maintenance_part: inactive, description: 'OUTRA') }

      it 'suggests its values' do
        form = described_class.for_item(part.item)
        form.suggest_catalog_values

        expect(form.description).to eq('LONA ANTIGA')
      end
    end
  end

  describe '#save' do
    it 'adds the part to the order and recalculates the totals' do
      form = described_class.new(maintenance_order:, code: ' lf-123 ', description: ' lona  de freio ', quantity: '2,5',
                                 unit: 'kg', source_type: 'purchase', document_number: ' NF 4512 ', unit_price: '1.234,56')

      expect { expect(form.save).to be(true) }.to change(MaintenanceOrderPart, :count).by(1).and change(MaintenanceOrderItem, :count).by(1)

      expect(MaintenanceOrderPart.last).to have_attributes(
        tenant:, maintenance_order:, code: 'LF-123', description: 'LONA DE FREIO', quantity: BigDecimal('2.5'), unit: 'KG',
        source_type: 'purchase', document_number: 'NF 4512', unit_price_cents: 123_456, total_cents: 308_640
      )
      expect(MaintenanceOrderItem.last).to have_attributes(
        tenant:, maintenance_order:, itemizable: MaintenanceOrderPart.last, description: 'LONA DE FREIO', notes: nil, total_cents: 308_640,
        position: 1
      )
      expect(maintenance_order.reload).to have_attributes(parts_total_cents: 308_640, total_cents: 308_640)
    end

    it 'accepts a stock part without price' do
      form = described_class.new(maintenance_order:, description: 'Óleo 15W40', quantity: '30', unit: 'L')

      expect(form.save).to be(true)
      expect(MaintenanceOrderPart.last).to have_attributes(source_type: 'stock', unit_price_cents: 0, total_cents: 0)
    end

    it 'rejects a part without description and with a zero quantity or a bad price' do
      form = described_class.new(maintenance_order:, description: ' ', quantity: '0', source_type: 'loan', unit_price: 'abc')

      expect { expect(form.save).to be_falsey }.not_to change(MaintenanceOrderPart, :count)
      expect(form.errors.full_messages).to contain_exactly('Descrição não pode ficar em branco', 'Quantidade deve ser maior que 0',
                                                           'Origem não está incluído na lista', 'Valor unitário não é um valor válido')
    end

    context 'when the part is registered' do
      let!(:lining) do
        create(:maintenance_part, tenant:, code: 'LF-123', description: 'LONA DE FREIO', unit: 'UN', unit_price_cents: 8_500)
      end
      let!(:inactive) { create(:maintenance_part, tenant:, description: 'LONA ANTIGA', active: false) }

      it 'fills the blank fields from the registered part' do
        form = described_class.new(maintenance_order:, maintenance_part_id: lining.id, quantity: '2')

        expect(form.save).to be(true)
        expect(MaintenanceOrderPart.last).to have_attributes(maintenance_part: lining, code: 'LF-123', description: 'LONA DE FREIO',
                                                             unit: 'UN', unit_price_cents: 8_500, total_cents: 17_000)
      end

      it 'keeps the values typed on the order' do
        form = described_class.new(maintenance_order:, maintenance_part_id: lining.id, quantity: '1', unit_price: '90,00')

        expect(form.save).to be(true)
        expect(MaintenanceOrderPart.last).to have_attributes(maintenance_part: lining, unit_price_cents: 9_000)
      end

      it 'rejects an inactive part' do
        form = described_class.new(maintenance_order:, maintenance_part_id: inactive.id, quantity: '1')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to include('Peça do cadastro não está cadastrada como peça ativa')
      end

      it 'keeps offering an inactive part already used on the item' do
        part = create(:maintenance_order_part, maintenance_order:, maintenance_part: inactive, description: 'LONA ANTIGA')

        expect(described_class.for_item(part.item).maintenance_parts).to contain_exactly(lining, inactive)
      end
    end

    context 'when the part already exists' do
      let!(:part) { create(:maintenance_order_part, maintenance_order:, quantity: 4, unit_price_cents: 8_500, total_cents: 34_000) }

      it 'loads the values in the Brazilian format and updates the part' do
        form = described_class.for_item(part.item)

        expect(form).to have_attributes(quantity: '4', unit_price: '85,00', source_type: 'stock')

        form.assign_attributes(quantity: '6')

        expect { expect(form.save).to be(true) }.not_to change(MaintenanceOrderPart, :count)
        expect(part.reload).to have_attributes(quantity: 6, total_cents: 51_000)
        expect(part.item.reload).to have_attributes(total_cents: 51_000, description: 'LONA DE FREIO')
        expect(maintenance_order.reload.total_cents).to eq(51_000)
      end
    end
  end
end
