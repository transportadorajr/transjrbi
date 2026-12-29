require 'rails_helper'

RSpec.describe TruckGroupForm do
  let(:tenant) { create(:tenant) }

  describe '#save' do
    let!(:document) { create(:atua_transport_document, tenant:, axles: 9, freight_cents: 1_000_000) }

    it 'creates the group and calculates the fuel of its transport documents' do
      form = described_class.new(tenant:, name: ' Rodotrem ', axles: ['', '9'], fuel_percentage: '32.5', active: '1')

      expect { expect(form.save).to be(true) }.to change(TruckGroup, :count).by(1).and change(FreightExpense, :count).by(1)

      truck_group = TruckGroup.last
      expect(truck_group).to have_attributes(tenant:, name: 'Rodotrem', axles: [9], fuel_percentage: BigDecimal('32.5'), activated?: true)
      expect(FreightExpense.last).to have_attributes(transport_document: document, kind_type: 'fuel', truck_group:, amount_cents: 325_000)
    end

    it 'creates the group of the remaining axles ignoring the checked axle counts' do
      create(:truck_group, tenant:, axles: [9], fuel_percentage: 0)
      truck = create(:atua_transport_document, tenant:, axles: 4, freight_cents: 1_000_000)
      form = described_class.new(tenant:, name: 'Outros', axles: ['', '3'], remaining_axles: '1', fuel_percentage: '33', active: '1')

      expect { expect(form.save).to be(true) }.to change(TruckGroup, :count).by(1).and change(FreightExpense, :count).by(1)

      truck_group = TruckGroup.last
      expect(truck_group).to have_attributes(name: 'Outros', axles: [], remaining_axles: true, fuel_percentage: BigDecimal('33'))
      expect(FreightExpense.last).to have_attributes(transport_document: truck, truck_group:, amount_cents: 330_000)
      expect(FreightExpense.exists?(transport_document: document)).to be(false)
    end

    it 'creates a group of plates normalizing them and calculates the fuel by the plate' do
      truck = create(:atua_transport_document, tenant:, plate: 'BAV5A04', axles: 6, freight_cents: 1_000_000)
      form = described_class.new(tenant:, name: 'Utinga', axles: [''], plate_periods_attributes: [{ plate: 'bav-5a04' }, { plate: 'EVO8C24' }, { plate: '' }], fuel_percentage: '28', active: '1')

      expect { expect(form.save).to be(true) }.to change(TruckGroup, :count).by(1).and change(FreightExpense, :count).by(1)

      truck_group = TruckGroup.last
      expect(truck_group).to have_attributes(name: 'Utinga', axles: [], plates: %w[BAV5A04 EVO8C24], fuel_percentage: BigDecimal('28'))
      expect(FreightExpense.last).to have_attributes(transport_document: truck, truck_group:, amount_cents: 280_000)
    end

    it 'rejects a plate with an invalid format' do
      form = described_class.new(tenant:, name: 'Utinga', plate_periods_attributes: [{ plate: 'BAV5A04' }, { plate: 'EVO' }], fuel_percentage: '28')

      expect { expect(form.save).to be_falsey }.not_to change(TruckGroup, :count)
      expect(form.errors.full_messages).to eq(['Placa 2 (EVO): Placa não é válida'])
    end

    it 'ignores the plates of the group of the remaining axles' do
      form = described_class.new(tenant:, name: 'Outros', plate_periods_attributes: [{ plate: 'BAV5A04' }], remaining_axles: '1', fuel_percentage: '33')

      expect(form.save).to be(true)
      expect(TruckGroup.last.plates).to eq([])
      expect(TruckGroupPlate.count).to eq(0)
    end

    context 'when a truck leaves a group of plates' do
      let!(:rodotrem) { create(:truck_group, tenant:) }
      let!(:utinga) { create(:truck_group, :utinga, tenant:) }
      let!(:before_leaving) { create(:atua_transport_document, tenant:, plate: 'BAV5A04', axles: 9, freight_cents: 1_000_000, issued_at: 10.days.ago) }
      let!(:after_leaving) { create(:atua_transport_document, tenant:, plate: 'BAV5A04', axles: 9, freight_cents: 1_000_000, issued_at: 2.days.ago) }
      let(:period) { utinga.plate_periods.find_by!(plate: 'BAV5A04') }
      let(:kept) { utinga.plate_periods.find_by!(plate: 'EVO8C24') }
      let(:form) { described_class.for_truck_group(utinga) }

      def fuel_groups
        [before_leaving, after_leaving].map { |document| FreightExpense.fuel.find_by!(transport_document: document).truck_group }
      end

      def rows(*plate_periods)
        form.assign_attributes(plate_periods_attributes: plate_periods)
        form.save
      end

      it 'keeps the group and the fuel of what was issued before it left' do
        expect { expect(rows({ id: period.id, plate: 'BAV5A04', ended_on: 5.days.ago.to_date }, { id: kept.id, plate: 'EVO8C24' })).to be(true) }
          .not_to change(TruckGroupPlate, :count)

        expect(period.reload).to have_attributes(started_on: nil, ended_on: 5.days.ago.to_date)
        expect(utinga.reload.plates).to eq(%w[EVO8C24])
        expect(fuel_groups).to eq([utinga, rodotrem])
      end

      it 'accepts the truck back in another period' do
        expect(rows({ id: period.id, plate: 'BAV5A04', ended_on: 5.days.ago.to_date }, { plate: 'BAV5A04', started_on: 3.days.ago.to_date })).to be(true)

        expect(utinga.reload.plate_periods.pluck(:plate, :started_on, :ended_on))
          .to contain_exactly(['BAV5A04', nil, 5.days.ago.to_date], ['BAV5A04', 3.days.ago.to_date, nil])
        expect(utinga.plates).to eq(%w[BAV5A04])
        expect(fuel_groups).to eq([utinga, utinga])
      end

      it 'accepts the truck in another group after it left' do
        rows({ id: period.id, plate: 'BAV5A04', ended_on: 5.days.ago.to_date })
        other = described_class.new(tenant:, name: 'Sider', fuel_percentage: '30',
                                    plate_periods_attributes: [{ plate: 'BAV5A04', started_on: 5.days.ago.to_date }])

        expect(other.save).to be_falsey
        other.assign_attributes(plate_periods_attributes: [{ plate: 'BAV5A04', started_on: 4.days.ago.to_date }])
        expect(other.save).to be(true)
      end

      it 'keeps the group when every truck has left it' do
        expect(rows({ id: period.id, plate: 'BAV5A04', ended_on: 5.days.ago.to_date })).to be(true)
        expect(utinga.reload).to have_attributes(plates: [], axles: [])
      end

      it 'rejects overlapping periods, an end before the start and future dates' do
        today = Date.current

        expect(rows({ id: period.id, plate: 'BAV5A04', ended_on: today }, { plate: 'BAV5A04', started_on: today },
                    { plate: 'EVO8C24', started_on: today, ended_on: today.yesterday }, { plate: 'EVU4D57', ended_on: today.tomorrow })).to be_falsey
        expect(form.errors.full_messages).to eq(
          ['Placa 2 (BAV5A04): Placa está repetida neste grupo com períodos que se sobrepõem',
           'Placa 3 (EVO8C24): Até não pode ser antes de "Desde"', 'Placa 4 (EVU4D57): Até não pode ser uma data futura'],
        )
        expect(period.reload.ended_on).to be_nil
      end

      it 'does not change a period of another group through its id' do
        stranger = create(:truck_group, :utinga, tenant: create(:tenant)).plate_periods.first

        expect(rows({ id: stranger.id, plate: 'EVU4D57' })).to be(true)
        expect(stranger.reload.plate).not_to eq('EVU4D57')
        expect(utinga.reload.plates).to eq(%w[EVU4D57])
      end
    end

    it 'rejects a group without the required fields' do
      form = described_class.new(tenant:, axles: [''], fuel_percentage: '')

      expect { expect(form.save).to be_falsey }.not_to change(TruckGroup, :count)
      expect(form.errors.full_messages).to contain_exactly(
        'Nome não pode ficar em branco', 'Quantidades de eixos não pode ficar em branco',
        'Combustível sobre o frete (%) não pode ficar em branco'
      )
    end

    it 'rejects an axle count out of the options and a fuel percentage above 100' do
      form = described_class.new(tenant:, name: 'Bitrem', axles: ['12'], fuel_percentage: '120')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to contain_exactly(
        'Quantidades de eixos não está incluído na lista', 'Combustível sobre o frete (%) deve ser menor ou igual a 100'
      )
    end

    it 'rejects a fuel percentage written as text' do
      %w[abc 32,5].each do |fuel_percentage|
        form = described_class.new(tenant:, name: 'Bitrem', axles: ['7'], fuel_percentage:)

        expect { expect(form.save).to be_falsey }.not_to change(TruckGroup, :count)
        expect(form.errors.full_messages).to eq(['Combustível sobre o frete (%) não é um número'])
      end
    end

    it 'rejects a fuel percentage below zero' do
      form = described_class.new(tenant:, name: 'Bitrem', axles: ['7'], fuel_percentage: '-1')

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Combustível sobre o frete (%) deve ser maior ou igual a 0'])
    end

    context 'with other groups of the tenant' do
      let!(:rodotrem) { create(:truck_group, tenant:) }

      before { create(:truck_group, :ls, tenant:, name: '6 eixos antigo', activated_at: nil) }

      it 'rejects a name already in use by the tenant' do
        form = described_class.new(tenant:, name: 'Rodotrem', axles: ['7'], fuel_percentage: '30')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['Nome já está em uso por outro grupo'])
      end

      it 'rejects an axle count already in another active group' do
        form = described_class.new(tenant:, name: 'Bitrem', axles: %w[7 9], fuel_percentage: '30')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['Quantidades de eixos 9 já estão em outro grupo ativo'])
      end

      it 'rejects a plate already in another active group' do
        create(:truck_group, :utinga, tenant:)
        form = described_class.new(tenant:, name: 'Santo Andre', plate_periods_attributes: [{ plate: 'BAV5A04' }], fuel_percentage: '30')

        expect(form.save).to be_falsey
        expect(form.errors.full_messages).to eq(['Placa 1 (BAV5A04): Placa já está em outro grupo ativo neste período'])
      end

      it 'loads the plates when editing a group of plates' do
        form = described_class.for_truck_group(create(:truck_group, :utinga, tenant:))

        expect(form.plate_periods.map(&:plate)).to eq(%w[BAV5A04 EVO8C24])
        expect(form).to be_valid
      end

      it 'accepts an axle count of an inactive group' do
        form = described_class.new(tenant:, name: '6 eixos', axles: ['6'], fuel_percentage: '30')

        expect(form.save).to be(true)
      end

      it 'accepts an inactive group with an axle count already in use' do
        form = described_class.new(tenant:, name: 'Rodotrem antigo', axles: ['9'], fuel_percentage: '30', active: '0')

        expect(form.save).to be(true)
        expect(TruckGroup.last.activated?).to be(false)
      end

      context 'with an active group of the remaining axles' do
        let!(:others) { create(:truck_group, :others, tenant:) }

        it 'rejects another active group of the remaining axles' do
          form = described_class.new(tenant:, name: 'Demais', remaining_axles: '1', fuel_percentage: '30')

          expect { expect(form.save).to be_falsey }.not_to change(TruckGroup, :count)
          expect(form.errors.full_messages).to eq(['Abrange os demais eixos já está em outro grupo ativo'])
        end

        it 'accepts an inactive group of the remaining axles' do
          form = described_class.new(tenant:, name: 'Demais', remaining_axles: '1', fuel_percentage: '30', active: '0')

          expect(form.save).to be(true)
        end

        it 'updates the group of the remaining axles' do
          form = described_class.for_truck_group(others)

          expect(form).to have_attributes(axles: [], remaining_axles: true, fuel_percentage: '33')

          form.assign_attributes(fuel_percentage: '30')

          expect(form.save).to be(true)
          expect(others.reload.fuel_percentage).to eq(BigDecimal('30'))
        end
      end

      it 'updates the group keeping its own name and axles and recalculates the fuel' do
        document.update!(issued_at: Time.current)
        form = described_class.for_truck_group(rodotrem)

        expect(form).to have_attributes(axles: [9], fuel_percentage: '35', active: true)

        expect(form.fuel_valid_month).to eq(Date.current.strftime('%Y-%m'))

        form.assign_attributes(fuel_valid_month: 'abc')
        expect(form.save).to be_falsey
        expect(form.errors).to be_of_kind(:fuel_valid_month, :invalid)

        form.assign_attributes(fuel_valid_month: 1.month.from_now.strftime('%Y-%m'))
        expect(form.save).to be_falsey
        expect(form.errors).to be_of_kind(:fuel_valid_month, :future)

        form.assign_attributes(fuel_valid_month: Date.current.strftime('%Y-%m'), fuel_percentage: '40')

        expect { expect(form.save).to be(true) }.not_to change(TruckGroup, :count)
        expect(rodotrem.reload.fuel_percentage).to eq(BigDecimal('40'))
        expect(FreightExpense.fuel.sole).to have_attributes(transport_document: document, amount_cents: 400_000)
      end
    end
  end
end
