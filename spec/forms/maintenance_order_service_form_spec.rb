require 'rails_helper'

RSpec.describe MaintenanceOrderServiceForm do
  let(:tenant) { create(:tenant) }
  let!(:maintenance_order) { create(:maintenance_order, tenant:) }
  let!(:supplier) { create(:supplier, tenant:, name: 'RETÍFICA IPATINGA') }
  let!(:part) { create(:maintenance_order_part, maintenance_order:, total_cents: 10_000) }

  describe '#suggest_catalog_values' do
    let!(:grinding) { create(:maintenance_service, tenant:, description: 'RETÍFICA DO TAMBOR', price_cents: 45_000) }
    let!(:welding) { create(:maintenance_service, tenant:, description: 'SOLDA', price_cents: 0) }
    let!(:stranger) { create(:maintenance_service, description: 'SOLDA DE OUTRA') }

    def suggested(maintenance_service_id, quoted: nil)
      form = described_class.new(maintenance_order:, maintenance_service_id:, description: 'Outro', quoted:)
      form.suggest_catalog_values
      form.attributes.symbolize_keys.slice(*described_class::CATALOG_ATTRIBUTES)
    end

    it 'replaces the description and fills the blank quoted value' do
      expect(suggested(grinding.id)).to eq(description: 'RETÍFICA DO TAMBOR', quoted: '450,00')
    end

    it 'keeps the quoted value already typed' do
      expect(suggested(grinding.id, quoted: '420,00')).to eq(description: 'RETÍFICA DO TAMBOR', quoted: '420,00')
    end

    it 'leaves the quoted value blank for a service without price' do
      expect(suggested(welding.id)).to eq(description: 'SOLDA', quoted: nil)
    end

    it 'keeps the values without a service or with one of another tenant' do
      expect([nil, stranger.id].map { |id| suggested(id, quoted: '1,00') }).to all(eq(description: 'Outro', quoted: '1,00'))
    end
  end

  describe '#save' do
    context 'when the service is registered' do
      let!(:grinding) { create(:maintenance_service, tenant:, description: 'RETÍFICA DO TAMBOR', price_cents: 45_000) }

      it 'fills the description and the quoted value from the registered service' do
        form = described_class.new(maintenance_order:, maintenance_service_id: grinding.id, supplier_id: supplier.id)

        expect(form.save).to be(true)
        expect(MaintenanceOrderService.last).to have_attributes(maintenance_service: grinding, description: 'RETÍFICA DO TAMBOR',
                                                                quoted_cents: 45_000)
        expect(MaintenanceOrderService.last.item).to have_attributes(maintenance_order:, description: 'RETÍFICA DO TAMBOR', total_cents: 45_000,
                                                                     position: 2)
      end

      it 'keeps the quoted value of the supplier' do
        form = described_class.new(maintenance_order:, maintenance_service_id: grinding.id, supplier_id: supplier.id, quoted: '420,00')

        expect(form.save).to be(true)
        expect(MaintenanceOrderService.last).to have_attributes(quoted_cents: 42_000)
      end

      it 'rejects a service of another tenant' do
        stranger = create(:maintenance_service, description: 'SOLDA')
        form = described_class.new(maintenance_order:, maintenance_service_id: stranger.id, supplier_id: supplier.id, description: 'Solda')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to include('Serviço do cadastro não está cadastrado como serviço ativo')
      end
    end

    it 'adds the service to the order and recalculates the totals with the approved value' do
      form = described_class.new(maintenance_order:, supplier_id: supplier.id, description: ' Retífica do tambor ', quote_number: ' 77 ',
                                 quoted: '450,00', approved: '420,00', approved_by_name: ' marcos ', invoice_number: '9981')

      expect { expect(form.save).to be(true) }.to change(MaintenanceOrderService, :count).by(1)

      expect(MaintenanceOrderService.last).to have_attributes(
        tenant:, maintenance_order:, supplier:, description: 'Retífica do tambor', quote_number: '77', quoted_cents: 45_000,
        approved_cents: 42_000, approved_by_name: 'MARCOS', invoice_number: '9981'
      )
      expect(maintenance_order.reload).to have_attributes(parts_total_cents: 10_000, services_total_cents: 42_000, total_cents: 52_000)
    end

    it 'uses the quoted value while the service is not approved' do
      form = described_class.new(maintenance_order:, supplier_id: supplier.id, description: 'Alinhamento', quoted: '180,00')

      expect(form.save).to be(true)
      expect(MaintenanceOrderService.last.approved_cents).to be_nil
      expect(maintenance_order.reload.services_total_cents).to eq(18_000)
    end

    it 'rejects a service without description or with bad values' do
      form = described_class.new(maintenance_order:, description: ' ', quoted: 'x', approved: '-')

      expect { expect(form.save).to be_falsey }.not_to change(MaintenanceOrderService, :count)
      expect(form.errors.full_messages).to contain_exactly('Serviço não pode ficar em branco', 'Valor orçado não é um valor válido',
                                                           'Valor aprovado não é um valor válido')
    end

    it 'adds a service without supplier' do
      form = described_class.new(maintenance_order:, description: 'Troca das lonas', quoted: '150,00')

      expect { expect(form.save).to be(true) }.to change(MaintenanceOrderService, :count).by(1)
      expect(MaintenanceOrderService.last).to have_attributes(supplier: nil, description: 'Troca das lonas', quoted_cents: 15_000)
    end

    it 'rejects an inactive supplier or one of another tenant' do
      [create(:supplier, tenant:, active: false), create(:supplier)].each do |other|
        form = described_class.new(maintenance_order:, supplier_id: other.id, description: 'Alinhamento')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['Fornecedor não está cadastrado como fornecedor ativo'])
      end
    end

    context 'when the service already exists' do
      let!(:service) { create(:maintenance_order_service, maintenance_order:, supplier:, quoted_cents: 45_000, approved_cents: nil) }

      it 'loads the values in the Brazilian format and records the approval' do
        form = described_class.for_item(service.item)

        expect(form).to have_attributes(quoted: '450,00', approved: nil)

        form.assign_attributes(approved: '400,00', approved_by_name: 'Marcos')

        expect(form.save).to be(true)
        expect(service.reload).to have_attributes(approved_cents: 40_000, approved_by_name: 'MARCOS')
        expect(service.item.reload.total_cents).to eq(40_000)
        expect(maintenance_order.reload.total_cents).to eq(50_000)
      end
    end
  end
end
