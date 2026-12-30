require 'rails_helper'

RSpec.describe Dashboard::Freight do
  subject(:dashboard) do
    described_class.new(tenant.atua_transport_documents,
                        manifests: tenant.atua_manifests, dimension:, period: october)
  end

  let!(:tenant) { create(:tenant) }
  let(:october) { Date.new(2026, 10, 1)..Date.new(2026, 10, 31) }
  let(:dimension) { 'vehicle' }

  describe '#ranking_rows' do
    let(:dimension) { 'origin' }

    def create_complement(**attributes)
      create(:atua_transport_document, tenant:, document_kind: 'ce', posted_on: Date.new(2026, 10, 2),
                                       issued_at: Time.zone.local(2026, 10, 2), origin_state: 'PR', **attributes)
    end

    before do
      15.times { |index| create_complement(origin_city: "CIDADE #{index}", freight_cents: 500_000 + index) }
      create_complement(origin_city: 'CIDADE MENOR', freight_cents: 200_000)
      create_complement(origin_city: 'FOZ DO IGUACU', taker_name: 'ARCELORMITTAL BRASIL S.A.', freight_cents: 100_000)
      create_complement(origin_city: 'FOZ DO IGUACU', taker_name: 'ARAUCO BRASIL', freight_cents: 50_000)
    end

    it 'keeps both Foz do Iguacu origins in the chart even below the ranking limit' do
      labels = dashboard.ranking_rows.map(&:label)

      expect(labels.size).to eq(17)
      expect(labels.last(2)).to eq(['FOZ DO IGUAÇU EXPORTAÇÃO/PR', 'FOZ DO IGUAÇU NACIONAL/PR'])
      expect(labels).not_to include('CIDADE MENOR/PR')
    end
  end

  describe '#sorted_rows' do
    before do
      create(:atua_transport_document, tenant:, document_kind: 'ce', posted_on: Date.new(2026, 10, 2), issued_at: Time.zone.local(2026, 10, 2),
                                       plate: 'BBB2B22', freight_cents: 300_000)
      expensive = create(:atua_transport_document, tenant:, document_kind: 'ce', posted_on: Date.new(2026, 10, 3),
                                                   issued_at: Time.zone.local(2026, 10, 3), plate: 'AAA1A11', freight_cents: 500_000)
      create(:atua_transport_document, tenant:, document_kind: 'ce', posted_on: Date.new(2026, 10, 4), issued_at: Time.zone.local(2026, 10, 4),
                                       plate: 'CCC3C33', freight_cents: 100_000)
      create(:freight_expense, tenant:, transport_document: expensive, amount_cents: 450_000)
    end

    it 'sorts by the label, the gross and the net in both directions' do
      expect(dashboard.sorted_rows('label', 'asc').map(&:label)).to eq(%w[AAA1A11 BBB2B22 CCC3C33])
      expect(dashboard.sorted_rows('label', 'desc').map(&:label)).to eq(%w[CCC3C33 BBB2B22 AAA1A11])
      expect(dashboard.sorted_rows('gross', 'desc').map(&:label)).to eq(%w[AAA1A11 BBB2B22 CCC3C33])
      expect(dashboard.sorted_rows('net', 'desc').map(&:label)).to eq(%w[BBB2B22 CCC3C33 AAA1A11])
    end

    it 'keeps the default order for an unknown column' do
      expect(dashboard.sorted_rows('plate', 'asc')).to eq(dashboard.rows)
      expect(dashboard.sorted_rows(nil, nil)).to eq(dashboard.rows)
    end

    it 'does not change the ranking' do
      dashboard.sorted_rows('net', 'desc')

      expect(dashboard.ranking_rows.map(&:label)).to eq(%w[AAA1A11 BBB2B22 CCC3C33])
    end
  end

  describe '#per_km_ranking_data' do
    let(:dimension) { 'customer_group' }

    before do
      [['LONGA', 7100, 41_001, '74001', 1_000_000, 1000], ['CURTA', 7200, 41_002, '74002', 500_000, 100]].each do |name, code, manifest, number, cents, km|
        create(:atua_customer, tenant:, code:, customer_group: create(:customer_group, tenant:, name:))
        create(:atua_manifest, tenant:, code: manifest, plate: "RVR#{code}", trip_started_at: Time.zone.local(2026, 10, 2, 8))
        create(:atua_transport_document, tenant:, number:, freight_cents: cents, plate: "RVR#{code}", taker_code: code)
        create(:atua_manifest_document, tenant:, manifest_code: manifest, transport_document_number: number, calculated_distance_km: km)
      end
    end

    it 'plots the groups from the highest gross freight per km to the lowest' do
      expect(dashboard.ranking_rows.map(&:label)).to eq(%w[LONGA CURTA])
      expect(dashboard.per_km_ranking_data.first[:data].to_a).to eq([['CURTA', 50.0], ['LONGA', 10.0]])
    end

    it 'plots the groups from the lowest gross freight per km to the highest' do
      expect(dashboard.per_km_ranking_data('asc').first[:data].to_a).to eq([['LONGA', 10.0], ['CURTA', 50.0]])
    end
  end

  context 'without documents in the period' do
    it 'is empty' do
      expect(dashboard).to be_empty
      expect(dashboard.rows).to eq([])
      expect(dashboard.gross).to eq(Money.from_cents(0))
      expect(dashboard.total).to have_attributes(trips_count: 0, loaded_km: 0, empty_km: nil, empty_share: nil, gross: Money.from_cents(0),
                                                 net: Money.from_cents(0), gross_per_km: nil, net_per_km: nil, share: BigDecimal('0'))
    end
  end

  context 'when a correction letter moved a CT-e to the truck of a later MDF-e' do
    let!(:corrected) do
      create(:atua_transport_document, tenant:, number: '74001', freight_cents: 300_000, plate: 'BBB2B22', issued_at: Time.zone.local(2026, 10, 2, 8))
    end

    before do
      [[41_001, 'AAA1A11', 2, 400, 90], [41_002, 'BBB2B22', 3, 300, 50]].each do |code, plate, day, distance_km, empty_km|
        create(:atua_manifest, tenant:, code:, plate:, trip_started_at: Time.zone.local(2026, 10, day, 8))
        create(:atua_manifest_document, tenant:, manifest_code: code, transport_document_number: '74001', calculated_distance_km: distance_km)
        create(:empty_leg, tenant:, plate:, previous_manifest_code: code - 1000, next_manifest_code: code, distance_km: empty_km)
      end
    end

    it 'takes the loaded and the empty km from the trip of the current truck' do
      expect(Atua::Manifest.count).to eq(2)
      expect(dashboard.rows.sole).to have_attributes(label: 'BBB2B22', trips_count: 1, gross: Money.from_cents(300_000), loaded_km: 300, empty_km: 50,
                                                     gross_per_km: Money.from_cents(1_000))
    end

    it 'takes the km from the first trip when no MDF-e has the current truck' do
      corrected.update!(plate: 'CCC3C33')

      expect(dashboard.rows.sole).to have_attributes(label: 'CCC3C33', trips_count: 1, loaded_km: 400, empty_km: 90)
    end
  end

  context 'with trips, complements and documents left out' do
    let!(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
    let!(:grouped_taker) { create(:atua_customer, tenant:, code: 7100, customer_group: usiminas) }
    let!(:loose_taker) { create(:atua_customer, tenant:, code: 7200) }

    let!(:first_trip) do
      create(:atua_manifest, tenant:, code: 41_001, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 10, 2, 8))
    end
    let!(:second_trip) do
      create(:atua_manifest, tenant:, code: 41_002, plate: 'RVR8J90', trip_started_at: Time.zone.local(2026, 10, 10, 7))
    end
    let!(:repeated_trip) do
      create(:atua_manifest, tenant:, code: 41_003, plate: 'RVR8J90', trip_started_at: Time.zone.local(2026, 10, 20, 7))
    end
    let!(:canceled_trip) do
      create(:atua_manifest, tenant:, code: 41_004, plate: 'RVR7H89', status: 'Cancelado', trip_started_at: Time.zone.local(2026, 10, 3))
    end
    let!(:september_trip) do
      create(:atua_manifest, tenant:, code: 41_005, plate: 'RVR7H89', trip_started_at: Time.zone.local(2026, 9, 28, 9))
    end

    let!(:steel) do
      create(:atua_transport_document, tenant:, number: '74001', freight_cents: 1_000_000, posted_on: Date.new(2026, 9, 30),
                                       plate: 'RVR2C34', trailer_plate: 'RVR9C02', driver_code: 10, driver_name: 'JOSE SILVA',
                                       taker_code: 7100, origin_city: 'IPATINGA', origin_state: 'MG')
    end
    let!(:coil) do
      create(:atua_transport_document, tenant:, number: '74002', freight_cents: 500_000, plate: 'RVR2C34', trailer_plate: 'RVR9C02',
                                       driver_code: 10, driver_name: 'JOSE SILVA', taker_code: 7200, origin_city: 'IPATINGA',
                                       origin_state: 'MG')
    end
    let!(:plate) do
      create(:atua_transport_document, tenant:, number: '74003', freight_cents: 400_000, plate: 'RVR8J90', driver_code: 20,
                                       driver_name: 'MARIA SOUZA', taker_code: 7100, origin_city: 'BELO HORIZONTE', origin_state: 'MG')
    end
    let!(:complement) do
      create(:atua_transport_document, tenant:, number: '3547', document_kind: 'ce', freight_cents: 100_000,
                                       posted_on: Date.new(2026, 10, 15), plate: 'RVR8J90', driver_code: 20, driver_name: 'MARIA SOUZA',
                                       taker_code: 7100, origin_city: 'BELO HORIZONTE', origin_state: 'MG')
    end
    let!(:late_complement) do
      create(:atua_transport_document, tenant:, number: '3548', document_kind: 'ce', freight_cents: 90_000, posted_on: Date.new(2026, 11, 1))
    end
    let!(:unmanifested) { create(:atua_transport_document, tenant:, number: '74005', freight_cents: 900_000, posted_on: Date.new(2026, 10, 5)) }
    let!(:on_canceled_trip) { create(:atua_transport_document, tenant:, number: '74004', freight_cents: 800_000) }
    let!(:canceled) do
      create(:atua_transport_document, tenant:, number: '74006', freight_cents: 600_000, canceled_at: Time.zone.local(2026, 10, 3))
    end
    let!(:september) do
      create(:atua_transport_document, tenant:, number: '74007', freight_cents: 700_000, posted_on: Date.new(2026, 10, 1), plate: 'RVR7H89')
    end

    before do
      create(:atua_manifest_document, tenant:, manifest_code: 41_001, transport_document_number: '74001',
                                      calculated_distance_km: 500, document_distance_km: 480)
      create(:atua_manifest_document, tenant:, manifest_code: 41_001, transport_document_number: '74002',
                                      calculated_distance_km: 300, document_distance_km: 520)
      create(:atua_manifest_document, tenant:, manifest_code: 41_001, transport_document_number: '74006',
                                      calculated_distance_km: 300, document_distance_km: 300)
      create(:atua_manifest_document, tenant:, manifest_code: 41_002, transport_document_number: '74003',
                                      calculated_distance_km: 200, document_distance_km: nil)
      create(:atua_manifest_document, tenant:, manifest_code: 41_003, transport_document_number: '74003',
                                      calculated_distance_km: 999, document_distance_km: 999)
      create(:atua_manifest_document, tenant:, manifest_code: 41_004, transport_document_number: '74004', calculated_distance_km: 100)
      create(:atua_manifest_document, tenant:, manifest_code: 41_005, transport_document_number: '74007', calculated_distance_km: 100)
      create(:empty_leg, tenant:, plate: 'RVR2C34', previous_manifest_code: 40_999, next_manifest_code: 41_001, distance_km: 80)
      create(:empty_leg, tenant:, plate: 'RVR8J90', previous_manifest_code: 41_002, next_manifest_code: 41_003, distance_km: 70)

      create(:freight_expense, tenant:, transport_document: steel, amount_cents: 20_000)
      create(:freight_expense, :tonnage, tenant:, transport_document: steel, amount_cents: 30_000)
      create(:atua_expense, tenant:, cost_object: steel, history_code: 72, total_cents: 15_000)
      create(:atua_expense, tenant:, cost_object: steel, total_cents: 99_000, removed_from_atua_at: Time.current)
      create(:atua_expense, tenant:, cost_object: nil, total_cents: 88_000)

      other_tenant = create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra')
      create(:atua_manifest, tenant: other_tenant, code: 41_001, plate: 'OUT1A11', trip_started_at: Time.zone.local(2026, 10, 2))
      create(:atua_transport_document, tenant: other_tenant, number: '74001', freight_cents: 5_000_000)
      create(:atua_manifest_document, tenant: other_tenant, manifest_code: 41_001, transport_document_number: '74001',
                                      calculated_distance_km: 50)
    end

    it 'sums the gross and net freight of every document issued in the period, dividing only by the loaded km of the trips' do
      expect(Atua::TransportDocument.count).to eq(10)
      expect(dashboard.total).to have_attributes(
        label: 'Total',
        trips_count: 3,
        loaded_km: BigDecimal('820'),
        empty_km: BigDecimal('80'),
        empty_share: BigDecimal('13.3'),
        gross: Money.from_cents(4_490_000),
        freight_expenses: Money.from_cents(50_000),
        expenses: Money.from_cents(15_000),
        toll: Money.from_cents(0),
        net: Money.from_cents(4_425_000),
        gross_per_km: Money.from_cents(3_171),
        net_per_km: Money.from_cents(3_091),
        share: BigDecimal('100'),
      )
      expect(dashboard.gross).to eq(dashboard.total.gross)
      expect(dashboard.net).to eq(dashboard.total.net)
    end

    it 'exposes the gross, net and km the per km is calculated on and the documents left out of it' do
      base = dashboard.per_km_base

      expect(base).to have_attributes(gross: Money.from_cents(2_600_000), net: Money.from_cents(2_535_000), loaded_km: BigDecimal('820'),
                                      excluded_count: 4, excluded_gross: Money.from_cents(1_890_000), excluded_net: Money.from_cents(1_890_000))
      expect(base.gross + base.excluded_gross).to eq(dashboard.total.gross)
      expect(base.net + base.excluded_net).to eq(dashboard.total.net)
      expect((base.gross.cents / base.loaded_km).round).to eq(dashboard.total.gross_per_km.cents)
    end

    context 'with documents linked to no trip' do
      let!(:unlinked_in_november) do
        create(:atua_transport_document, tenant:, number: '74008', freight_cents: 300_000, issued_at: Time.zone.local(2026, 11, 1, 0, 10),
                                         posted_on: Date.new(2026, 11, 1))
      end
      let!(:unlinked_canceled) do
        create(:atua_transport_document, tenant:, number: '74009', freight_cents: 200_000, canceled_at: Time.zone.local(2026, 10, 3))
      end

      it 'adds the documents without a valid trip to the gross and the net freight of the period, keeping them out of the trips' do
        expect(Atua::TransportDocument.where(tenant:).count).to eq(11)
        expect(dashboard.total).to have_attributes(trips_count: 3, gross: Money.from_cents(4_490_000), net: Money.from_cents(4_425_000))
      end
    end

    context 'with documents issued in one month and carried in the next' do
      before do
        create(:atua_manifest, tenant:, code: 41_010, plate: 'RHJ5A50', trip_started_at: Time.zone.local(2026, 10, 2, 9))
        create(:atua_manifest, tenant:, code: 41_011, plate: 'RHJ5A50', trip_started_at: Time.zone.local(2026, 11, 1, 8))
        create(:atua_transport_document, tenant:, number: '74103', freight_cents: 607_332, plate: 'RHJ5A50',
                                         issued_at: Time.zone.local(2026, 9, 30, 18, 1), posted_on: Date.new(2026, 9, 30))
        create(:atua_transport_document, tenant:, number: '74990', freight_cents: 250_000, plate: 'RHJ5A50',
                                         issued_at: Time.zone.local(2026, 10, 31, 23, 50), posted_on: Date.new(2026, 10, 31))
        create(:atua_manifest_document, tenant:, manifest_code: 41_010, transport_document_number: '74103', calculated_distance_km: 400)
        create(:atua_manifest_document, tenant:, manifest_code: 41_011, transport_document_number: '74990', calculated_distance_km: 300)
      end

      it 'bills the freight and the trip in the month the document was issued' do
        expect(dashboard.total).to have_attributes(trips_count: 4, gross: Money.from_cents(4_740_000))
        expect(dashboard.row_for('RHJ5A50')).to have_attributes(trips_count: 1, gross: Money.from_cents(250_000))
        expect(dashboard.monthly_data.first[:data].values_at('Set/2026', 'Out/2026')).to eq([6_073.32, 47_400.0])
      end
    end

    it 'groups by the truck plate' do
      expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.gross.cents, row.share] }).to eq(
        [
          ['Sem placa', 0, 1_790_000, BigDecimal('39.9')], ['RVR2C34', 1, 1_500_000, BigDecimal('33.4')],
          ['RVR7H89', 1, 700_000, BigDecimal('15.6')], ['RVR8J90', 1, 500_000, BigDecimal('11.1')]
        ],
      )
      expect(dashboard.rows.values_at(1, 3).map(&:to_h)).to eq(
        [
          { key: 'RVR2C34', label: 'RVR2C34', trips_count: 1, loaded_km: BigDecimal('520'), empty_km: BigDecimal('80'),
            empty_share: BigDecimal('13.3'), gross: Money.from_cents(1_500_000),
            freight_expenses: Money.from_cents(50_000), expenses: Money.from_cents(15_000), toll: Money.from_cents(0), undiscounted_toll: Money.from_cents(0),
            net: Money.from_cents(1_435_000), gross_per_km: Money.from_cents(2_885), net_per_km: Money.from_cents(2_760),
            share: BigDecimal('33.4'), previous_gross: nil, awaiting_manifest: false, empty_base_km: BigDecimal('520'), empty_unmeasured_trips: 0,
            empty_unmeasured_km: BigDecimal('0') },
          { key: 'RVR8J90', label: 'RVR8J90', trips_count: 1, loaded_km: BigDecimal('200'), empty_km: nil,
            empty_share: nil, gross: Money.from_cents(500_000),
            freight_expenses: Money.from_cents(0), expenses: Money.from_cents(0), toll: Money.from_cents(0), undiscounted_toll: Money.from_cents(0), net: Money.from_cents(500_000),
            gross_per_km: Money.from_cents(2_000), net_per_km: Money.from_cents(2_000), share: BigDecimal('11.1'), previous_gross: nil,
            awaiting_manifest: false, empty_base_km: nil, empty_unmeasured_trips: 1, empty_unmeasured_km: BigDecimal('200') },
        ],
      )
    end

    it 'finds a row by its key, the total included' do
      expect(dashboard.row_for('RVR8J90')).to have_attributes(label: 'RVR8J90', gross: Money.from_cents(500_000))
      expect(dashboard.row_for('total')).to eq(dashboard.total)
    end

    it 'finds no row for a key out of the report' do
      expect(dashboard.row_for('OUT1A11')).to be_nil
    end

    it 'lists the freights of a truck, adding up to the gross of its row' do
      freights = dashboard.freights_for('RVR2C34')

      expect(freights.sum(&:freight_cents)).to eq(dashboard.row_for('RVR2C34').gross.cents)
      expect(freights).to all(have_attributes(plate: 'RVR2C34'))
      expect(dashboard.freights_for('OUT1A11')).to be_empty
    end

    it 'plots the gross freight per km only for the customer groups and the macro regions' do
      expect(dashboard.per_km_ranking?).to be(false)
    end

    it 'lists the freights of the trucks but not of the total' do
      expect(dashboard.lists_freights?('RVR2C34')).to be(true)
      expect(dashboard.lists_freights?('total')).to be(false)
    end

    context 'when grouped by driver' do
      let(:dimension) { 'driver' }

      it 'labels each row with the driver name' do
        expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.gross.cents] })
          .to eq([['Sem motorista', 1, 2_490_000], ['JOSE SILVA', 1, 1_500_000], ['MARIA SOUZA', 1, 500_000]])
      end

      it 'lists the freights of the driver' do
        key = dashboard.rows.find { |row| row.label == 'JOSE SILVA' }.key

        expect(dashboard.lists_freights?(key)).to be(true)
        expect(dashboard.freights_for(key).sum(&:freight_cents)).to eq(1_500_000)
      end
    end

    context 'when grouped by customer group' do
      let(:dimension) { 'customer_group' }

      it 'lists the freights of its rows, the documents without a group included' do
        expect(dashboard.lists_freights?(usiminas.id.to_s)).to be(true)
        expect(dashboard.lists_freights?('')).to be(true)
        expect(dashboard.lists_freights?(nil)).to be(false)
      end

      it 'gives each freight of a shared trip its share of the km by its freight' do
        lines = dashboard.freight_lines_for(usiminas.id.to_s)

        expect(lines.map { |line| [line.transport_document.number, line.loaded_km&.round(2), line.gross_per_km&.cents, line.net_per_km&.cents] })
          .to eq([['74001', BigDecimal('346.67'), 2_885, 2_697], ['74003', BigDecimal('200'), 2_000, 2_000], ['3547', nil, nil, nil]])
        expect(Dashboard::FreightLine.gross_per_km(lines)).to eq(dashboard.row_for(usiminas.id.to_s).gross_per_km)
        expect(Dashboard::FreightLine.net_per_km(lines)).to eq(dashboard.row_for(usiminas.id.to_s).net_per_km)
      end

      it 'sorts the freights by the freight per km in both directions, the ones without km last' do
        numbers = ->(lines) { lines.map { |line| line.transport_document.number } }

        expect(numbers.call(dashboard.freight_lines_for(usiminas.id.to_s, 'gross_per_km', 'desc'))).to eq(%w[74001 74003 3547])
        expect(numbers.call(dashboard.freight_lines_for(usiminas.id.to_s, 'gross_per_km', 'asc'))).to eq(%w[74003 74001 3547])
        expect(numbers.call(dashboard.freight_lines_for(usiminas.id.to_s, 'net_per_km', 'asc'))).to eq(%w[74003 74001 3547])
        expect(numbers.call(dashboard.freight_lines_for(usiminas.id.to_s, 'plate', 'desc'))).to eq(numbers.call(dashboard.freight_lines_for(usiminas.id.to_s)))
      end

      it 'names the takers of the row without a group only' do
        Atua::TransportDocument.find_by!(tenant:, number: '74001').update!(taker_name: 'USIMINAS IPATINGA')
        ungrouped = dashboard.freights_for('').first
        ungrouped.update!(taker_name: 'CERCHOP')

        expect(dashboard.ungrouped_takers_for(dashboard.row_for(''))).to include('CERCHOP')
        expect(dashboard.ungrouped_takers_for(dashboard.row_for(''))).not_to include('USIMINAS IPATINGA')
        expect(dashboard.ungrouped_takers_for(dashboard.row_for(usiminas.id.to_s))).to be_empty
      end

      it 'splits a shared trip between the groups by their share of its freight' do
        expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.loaded_km, row.gross.cents] }).to eq(
          [
            ['Sem grupo', BigDecimal('1.33'), BigDecimal('273.33'), 2_990_000],
            ['USIMINAS', BigDecimal('1.67'), BigDecimal('546.67'), 1_500_000],
          ],
        )
        expect(dashboard.total).to have_attributes(trips_count: 3, loaded_km: BigDecimal('820'))
      end

      it 'plots the gross freight per km of the same groups of the ranking, in its order' do
        expect(dashboard.per_km_ranking?).to be(true)
        expect(dashboard.per_km_ranking_data).to eq([{ name: 'Frete bruto por km', data: { 'Sem grupo' => 43.9, 'USIMINAS' => 25.61 } }])
      end
    end

    context 'when grouped by origin' do
      let(:dimension) { 'origin' }

      it 'labels each row with the origin city and state' do
        expect(dashboard.rows.map { |row| [row.label, row.gross.cents, row.share] })
          .to eq([['Sem origem', 2_490_000, BigDecimal('55.5')], ['IPATINGA/MG', 1_500_000, BigDecimal('33.4')],
                  ['BELO HORIZONTE/MG', 500_000, BigDecimal('11.1')]])
      end
    end

    context 'when grouped by macro region' do
      let(:dimension) { 'macro_region' }

      before do
        create(:macro_region, tenant:)
        MacroRegions::AssignCommand.call(tenant)
      end

      it 'labels each row with the region of the origin and puts the other origins in other regions' do
        expect(dashboard.rows.map { |row| [row.label, row.gross.cents, row.share] })
          .to eq([['Outras Regiões', 2_990_000, BigDecimal('66.6')], ['VALE DO AÇO/MG', 1_500_000, BigDecimal('33.4')]])
      end
    end

    context 'with an unknown dimension' do
      let(:dimension) { 'payer' }

      it 'falls back to the customer group' do
        expect(dashboard.dimension).to eq('customer_group')
      end
    end

    it 'plots the ranking with the gross and the net freight' do
      expect(dashboard.ranking_data).to eq(
        [
          { name: 'Frete bruto', data: { 'Sem placa' => 17_900.0, 'RVR2C34' => 15_000.0, 'RVR7H89' => 7_000.0, 'RVR8J90' => 5_000.0 } },
          { name: 'Frete líquido', data: { 'Sem placa' => 17_900.0, 'RVR2C34' => 14_350.0, 'RVR7H89' => 7_000.0, 'RVR8J90' => 5_000.0 } },
        ],
      )
    end

    it 'plots the last six months by the issue date of the documents, with or without a valid trip' do
      expect(dashboard.history_period).to eq(Date.new(2026, 5, 1)..Date.new(2026, 10, 31))
      expect(dashboard.monthly_data).to eq(
        [
          { name: 'Frete bruto',
            data: { 'Mai/2026' => 0.0, 'Jun/2026' => 0.0, 'Jul/2026' => 0.0, 'Ago/2026' => 0.0, 'Set/2026' => 0.0,
                    'Out/2026' => 44_900.0 } },
          { name: 'Frete líquido',
            data: { 'Mai/2026' => 0.0, 'Jun/2026' => 0.0, 'Jul/2026' => 0.0, 'Ago/2026' => 0.0, 'Set/2026' => 0.0,
                    'Out/2026' => 44_250.0 } },
        ],
      )
    end
  end

  context 'with CEs carried by an own truck without an MDF-e' do
    before do
      create(:atua_transport_document, tenant:, number: '4633', document_kind: 'ce', service_kind: 'Subcontratação', plate: 'BEJ4G50',
                                       freight_cents: 1_363_054, distance_km: 1536, issued_at: Time.zone.local(2026, 10, 25, 11))
      create(:atua_transport_document, tenant:, number: '4292', document_kind: 'ce', service_kind: 'Normal', plate: 'SEP0J56',
                                       freight_cents: 794_970, distance_km: 760, issued_at: Time.zone.local(2026, 10, 5, 10))
    end

    it 'keeps every CE out of the trips, billing only its freight' do
      expect(Atua::TransportDocument.count).to eq(2)
      expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.loaded_km, row.gross.cents, row.gross_per_km] }).to eq(
        [['BEJ4G50', 0, 0, 1_363_054, nil], ['SEP0J56', 0, 0, 794_970, nil]],
      )
    end
  end

  context 'with a trip that loads in two cities and has no calculated empty km' do
    before do
      create(:atua_manifest, tenant:, code: 42_001, plate: 'RVR1A11', trip_started_at: Time.zone.local(2026, 10, 5, 6))
      create(:atua_transport_document, tenant:, number: '75001', freight_cents: 600_000, issued_at: Time.zone.local(2026, 10, 4, 10),
                                       plate: 'RVR1A11', trailer_plate: 'RVR1B22', driver_code: 30, driver_name: 'ANA LIMA',
                                       origin_city: 'CASCAVEL', origin_state: 'PR')
      create(:atua_transport_document, tenant:, number: '75002', freight_cents: 900_000, issued_at: Time.zone.local(2026, 10, 4, 14),
                                       plate: 'RVR1A11', trailer_plate: 'RVR1B22', driver_code: 31, driver_name: 'PEDRO ROCHA',
                                       origin_city: 'CAMPO MOURAO', origin_state: 'PR')
      create(:atua_manifest_document, tenant:, manifest_code: 42_001, transport_document_number: '75001', calculated_distance_km: 450)
      create(:atua_manifest_document, tenant:, manifest_code: 42_001, transport_document_number: '75002', calculated_distance_km: 380)
      create(:empty_leg, tenant:, plate: 'RVR1A11', previous_manifest_code: 41_999, next_manifest_code: 42_001,
                         status_type: 'unrouted', distance_km: nil)
    end

    it 'counts a single trip and divides only by its loaded km' do
      expect(Atua::TransportDocument.count).to eq(2)
      expect(dashboard.total).to have_attributes(trips_count: 1, loaded_km: BigDecimal('450'), gross: Money.from_cents(1_500_000),
                                                 gross_per_km: Money.from_cents(3_333))
    end

    context 'when grouped by origin' do
      let(:dimension) { 'origin' }

      it 'assigns each CT-e to its own origin city' do
        expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.loaded_km, row.gross.cents] })
          .to eq([['CAMPO MOURAO/PR', BigDecimal('0.6'), BigDecimal('270'), 900_000], ['CASCAVEL/PR', BigDecimal('0.4'), BigDecimal('180'), 600_000]])
      end
    end

    context 'when grouped by macro region' do
      let(:dimension) { 'macro_region' }

      before do
        create(:macro_region, tenant:, name: 'OESTE PARANA', state: 'PR', city_names: %w[Cascavel Corbélia])
        MacroRegions::AssignCommand.call(tenant)
      end

      it 'assigns each CT-e to the region of its own origin city' do
        expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.gross.cents] })
          .to eq([['Outras Regiões', BigDecimal('0.6'), 900_000], ['OESTE PARANA', BigDecimal('0.4'), 600_000]])
      end
    end

    context 'when grouped by driver' do
      let(:dimension) { 'driver' }

      it 'assigns each CT-e to its own driver' do
        expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.gross.cents] })
          .to eq([['PEDRO ROCHA', BigDecimal('0.6'), 900_000], ['ANA LIMA', BigDecimal('0.4'), 600_000]])
      end
    end
  end

  context 'with trips with and without a measured empty km and CT-es still awaiting their MDF-e' do
    before do
      create(:atua_manifest, tenant:, code: 43_001, plate: 'RVR3A11', trip_started_at: Time.zone.local(2026, 10, 5, 6))
      create(:atua_manifest, tenant:, code: 43_002, plate: 'RVR3A11', trip_started_at: Time.zone.local(2026, 10, 12, 6))
      create(:atua_manifest, tenant:, code: 43_003, plate: 'RVR4A22', trip_started_at: Time.zone.local(2026, 10, 6, 6))
      create(:atua_transport_document, tenant:, number: '76001', freight_cents: 500_000, plate: 'RVR3A11')
      create(:atua_transport_document, tenant:, number: '76002', freight_cents: 500_000, plate: 'RVR3A11')
      create(:atua_transport_document, tenant:, number: '76003', freight_cents: 400_000, plate: 'RVR4A22')
      create(:atua_transport_document, tenant:, number: '76004', freight_cents: 300_000, plate: 'RVR5A33')
      create(:atua_transport_document, tenant:, number: '76005', document_kind: 'ce', freight_cents: 200_000, plate: 'INT6R00')
      create(:atua_manifest_document, tenant:, manifest_code: 43_001, transport_document_number: '76001', calculated_distance_km: 400)
      create(:atua_manifest_document, tenant:, manifest_code: 43_002, transport_document_number: '76002', calculated_distance_km: 600)
      create(:atua_manifest_document, tenant:, manifest_code: 43_003, transport_document_number: '76003', calculated_distance_km: 300)
      create(:empty_leg, tenant:, plate: 'RVR3A11', next_manifest_code: 43_001, distance_km: 100)
      create(:empty_leg, tenant:, plate: 'RVR4A22', next_manifest_code: 43_003, distance_km: 0)
    end

    it 'leaves the trips without a measured empty km out of the empty share instead of counting them as zero' do
      expect(Atua::TransportDocument.count).to eq(5)
      expect(dashboard.row_for('RVR3A11')).to have_attributes(trips_count: 2, loaded_km: BigDecimal('1000'), empty_km: BigDecimal('100'),
                                                              empty_share: BigDecimal('20'))
      expect(dashboard.total).to have_attributes(trips_count: 3, loaded_km: BigDecimal('1300'), empty_km: BigDecimal('100'),
                                                 empty_share: BigDecimal('12.5'))
    end

    it 'keeps a zero empty share for a trip loaded where the previous one unloaded' do
      expect(dashboard.row_for('RVR4A22')).to have_attributes(empty_km: BigDecimal('0'), empty_share: BigDecimal('0'))
      expect(dashboard.row_for('RVR4A22')).not_to be_awaiting_manifest
    end

    it 'marks a row whose CT-es are not in an MDF-e yet as awaiting it' do
      expect(dashboard.row_for('RVR5A33')).to have_attributes(trips_count: 0, empty_km: nil, empty_share: nil)
      expect(dashboard.row_for('RVR5A33')).to be_awaiting_manifest
    end

    context 'with a value complement' do
      before do
        create(:atua_transport_document, tenant:, number: '76006', issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT, complemented_number: '76001',
                                         freight_cents: 100_000, plate:)
      end

      context 'when it is the only CT-e of the row' do
        let(:plate) { 'RVR6A44' }

        it 'does not mark the row, since a value complement never gets an MDF-e' do
          expect(dashboard.row_for('RVR6A44')).to have_attributes(trips_count: 0, empty_share: nil, gross: Money.from_cents(100_000))
          expect(dashboard.row_for('RVR6A44')).not_to be_awaiting_manifest
        end
      end

      context 'when the row also has a regular CT-e without an MDF-e' do
        let(:plate) { 'RVR5A33' }

        it 'keeps the row marked' do
          expect(dashboard.row_for('RVR5A33')).to have_attributes(gross: Money.from_cents(400_000))
          expect(dashboard.row_for('RVR5A33')).to be_awaiting_manifest
        end
      end
    end

    it 'does not mark the international CE, which never gets an MDF-e, as awaiting it' do
      expect(dashboard.row_for('INT6R00')).to have_attributes(trips_count: 0, empty_share: nil)
      expect(dashboard.row_for('INT6R00')).not_to be_awaiting_manifest
    end
  end

  context 'with a third party truck whose trip has an empty leg' do
    subject(:dashboard) do
      described_class.new(tenant.atua_transport_documents, manifests: tenant.atua_manifests, dimension:, period: october,
                                                           vehicle_ownership: VehicleOwnership.for(tenant))
    end

    before do
      create(:own_fleet, tenant:, plates: %w[RVR3A11])
      create(:atua_manifest, tenant:, code: 43_001, plate: 'RVR3A11', trip_started_at: Time.zone.local(2026, 10, 5, 6))
      create(:atua_manifest, tenant:, code: 43_004, plate: 'MAM5101', trip_started_at: Time.zone.local(2026, 10, 7, 6))
      create(:atua_transport_document, tenant:, number: '76001', freight_cents: 500_000, plate: 'RVR3A11')
      create(:atua_transport_document, tenant:, number: '76007', freight_cents: 600_000, plate: 'MAM5101')
      create(:atua_manifest_document, tenant:, manifest_code: 43_001, transport_document_number: '76001', calculated_distance_km: 400)
      create(:atua_manifest_document, tenant:, manifest_code: 43_004, transport_document_number: '76007', calculated_distance_km: 500)
      create(:empty_leg, tenant:, plate: 'RVR3A11', next_manifest_code: 43_001, distance_km: 100)
      create(:empty_leg, tenant:, plate: 'MAM5101', next_manifest_code: 43_004, distance_km: 300)
    end

    it 'keeps the third party in the billing but leaves its empty km out of the fleet empty share' do
      expect(dashboard.row_for('third_party')).to have_attributes(label: 'Terceiro', trips_count: 1, loaded_km: BigDecimal('500'),
                                                                  gross: Money.from_cents(600_000), empty_km: nil, empty_share: nil,
                                                                  empty_unmeasured_trips: 0)
      expect(dashboard.total).to have_attributes(trips_count: 2, loaded_km: BigDecimal('900'), gross: Money.from_cents(1_100_000),
                                                 empty_km: BigDecimal('100'), empty_base_km: BigDecimal('400'), empty_share: BigDecimal('20'),
                                                 empty_unmeasured_trips: 0)
    end

    it 'does not treat an own truck missing from the own fleet list as third party' do
      Atua::TransportDocument.where(plate: 'MAM5101').update_all(vehicle_ownership: 'Próprio')

      expect(dashboard.row_for('third_party')).to be_nil
      expect(dashboard.row_for('MAM5101')).to have_attributes(label: 'MAM5101', trips_count: 1, gross: Money.from_cents(600_000),
                                                              empty_km: BigDecimal('300'))
    end
  end

  context 'with trips of an own truck and of a third party truck' do
    before do
      create(:atua_manifest, tenant:, code: 43_001, plate: 'RVR3D45', trip_started_at: Time.zone.local(2026, 10, 6, 8))
      create(:atua_manifest, tenant:, code: 43_002, plate: 'RVR3D45', trip_started_at: Time.zone.local(2026, 4, 14, 8))
      create(:atua_manifest, tenant:, code: 43_003, plate: 'PUR1A81', trip_started_at: Time.zone.local(2026, 10, 8, 8))
      create(:atua_transport_document, tenant:, number: '76001', freight_cents: 1_000_000, plate: 'RVR3D45', vehicle_ownership: 'Próprio')
      create(:atua_transport_document, tenant:, number: '76002', freight_cents: 500_000, plate: 'PUR1A81', vehicle_ownership: 'Terceiro')
      create(:atua_manifest_document, tenant:, manifest_code: 43_001, transport_document_number: '76001', calculated_distance_km: 400)
      create(:atua_manifest_document, tenant:, manifest_code: 43_002, transport_document_number: '75900', calculated_distance_km: 500)
      create(:atua_manifest_document, tenant:, manifest_code: 43_003, transport_document_number: '76002', calculated_distance_km: 250)
      create(:empty_leg, tenant:, plate: 'RVR3D45', previous_manifest_code: 43_002, next_manifest_code: 43_001, distance_km: 100)
      create(:atua_expense, tenant:, plate: 'RVR3D45', history_code: 11, document_on: Date.new(2026, 5, 2), total_cents: 300_000)
      create(:atua_expense, tenant:, plate: 'RVR3D45', history_code: 396, document_on: Date.new(2026, 10, 7), total_cents: 20_000)
      create(:atua_expense, tenant:, plate: 'PUR1A81', history_code: 11, document_on: Date.new(2026, 10, 8), total_cents: 50_000)
    end

    it 'does not discount the fuel nor count the empty km of the own truck' do
      expect(Atua::Expense.count).to eq(3)
      expect(dashboard.rows.map { |row| [row.label, row.loaded_km, row.net.cents] })
        .to eq([['RVR3D45', BigDecimal('400'), 1_000_000], ['PUR1A81', BigDecimal('250'), 500_000]])
      expect(dashboard.total).to have_attributes(gross: Money.from_cents(1_500_000), net: Money.from_cents(1_500_000),
                                                 net_per_km: Money.from_cents(2_308))
      expect(dashboard.monthly_data.last[:data]['Out/2026']).to eq(15_000.0)
    end
  end

  context 'with a value complement that pays back the unloading of a trip in the next month' do
    before do
      create(:atua_manifest, tenant:, code: 43_001, plate: 'RVR3D45', trip_started_at: Time.zone.local(2026, 9, 28, 8))
      original = create(:atua_transport_document, tenant:, number: '76001', freight_cents: 1_000_000, plate: 'RVR3D45',
                                                  issued_at: Time.zone.local(2026, 9, 28, 10), posted_on: Date.new(2026, 9, 28))
      create(:atua_manifest_document, tenant:, manifest_code: 43_001, transport_document_number: '76001', calculated_distance_km: 400)
      create(:atua_expense, tenant:, history_code: 72, cost_object: original, total_cents: 73_600)
      create(:atua_transport_document, tenant:, number: '76050', issue_kind: Atua::TransportDocument::VALUE_COMPLEMENT, freight_cents: 73_600,
                                       plate: 'RVR3D45', complemented_transport_document: original, issued_at: Time.zone.local(2026, 10, 2, 10))
    end

    it 'counts the complement in the gross billing of its month and credits it to the net of the original trip' do
      expect(dashboard.total).to have_attributes(gross: Money.from_cents(73_600), net: Money.from_cents(0))
      expect(dashboard.monthly_data.first[:data].values_at('Set/2026', 'Out/2026')).to eq([10_000.0, 736.0])
      expect(dashboard.monthly_data.last[:data].values_at('Set/2026', 'Out/2026')).to eq([10_000.0, 0.0])
    end
  end

  context 'with tolls inside and outside the gross freight, with and without vouchers' do
    def trip(code, plate, number, **attributes)
      create(:atua_manifest, tenant:, code:, plate:, trip_started_at: Time.zone.local(2026, 10, 9, 8))
      create(:atua_transport_document, tenant:, number:, branch_code: 2, plate:, icms_cents: 0, **attributes)
      create(:atua_manifest_document, tenant:, manifest_code: code, transport_document_number: number, calculated_distance_km: 400)
    end

    def voucher(number, toll_cents, **attributes)
      create(:atua_toll_voucher, tenant:, transport_document_number: number, branch_code: 2, toll_cents:, **attributes)
    end

    before do
      trip(44_001, 'RVR1A11', '77001', freight_cents: 1_000_000, weight_freight_cents: 970_000, toll_cents: 30_000)
      trip(44_002, 'RVR2B22', '77002', freight_cents: 800_000, weight_freight_cents: 770_000, toll_cents: 30_000)
      trip(44_003, 'RVR3C33', '77003', freight_cents: 600_000, weight_freight_cents: 600_000, toll_cents: 40_000)
      trip(44_004, 'RVR4D44', '77004', freight_cents: 400_000, weight_freight_cents: 400_000, toll_cents: 0)
      trip(44_005, 'RVR5E55', '77005', freight_cents: 300_000, weight_freight_cents: 300_000, toll_cents: 0)
      voucher('77001', 58_500)
      voucher('77001', 10_000, canceled_on: Date.new(2026, 10, 10))
      voucher('77001', 20_000, removed_from_atua_at: Time.current)
      voucher('77003', 40_000)
      voucher('77004', 12_000)
      voucher('77005', 17_619, charged_toll_cents: 4_770, raw_data: { 'id_pedagio_empresa' => 1.0 })
    end

    it 'discounts the toll inside the freight ahead of the vouchers, then the company toll of an included voucher, then the driver toll, and nothing of a toll outside the freight' do
      expect(Atua::TransportDocument.count).to eq(5)
      expect(Atua::TollVoucher.count).to eq(6)
      expect(dashboard.rows.map { |row| [row.label, row.toll.cents, row.net.cents] }).to eq(
        [['RVR1A11', 30_000, 970_000], ['RVR2B22', 30_000, 770_000], ['RVR3C33', 0, 600_000], ['RVR4D44', 12_000, 388_000],
         ['RVR5E55', 4_770, 295_230]],
      )
      expect(dashboard.rows.map { |row| row.undiscounted_toll.cents }).to eq([0, 0, 40_000, 0, 0])
      expect(dashboard.total.toll_total).to eq(Money.from_cents(116_770))
      expect(dashboard.total).to have_attributes(gross: Money.from_cents(3_100_000), toll: Money.from_cents(76_770), net: Money.from_cents(3_023_230))
      expect(dashboard.net).to eq(Money.from_cents(3_023_230))
      expect(dashboard.monthly_data.last[:data]['Out/2026']).to eq(30_232.3)
    end
  end

  context 'with a period that ends before the end of the month' do
    let(:october) { Date.new(2026, 10, 1)..Date.new(2026, 10, 15) }

    before do
      create(:atua_manifest, tenant:, code: 45_001, plate: 'RVR6G78', trip_started_at: Time.zone.local(2026, 10, 10, 8))
      create(:atua_manifest, tenant:, code: 45_002, plate: 'RVR6G78', trip_started_at: Time.zone.local(2026, 10, 25, 8))
      create(:atua_transport_document, tenant:, number: '78001', freight_cents: 400_000, plate: 'RVR6G78')
      create(:atua_transport_document, tenant:, number: '78002', freight_cents: 600_000, plate: 'RVR6G78', issued_at: Time.zone.local(2026, 10, 24, 9))
      create(:atua_manifest_document, tenant:, manifest_code: 45_001, transport_document_number: '78001', calculated_distance_km: 200)
      create(:atua_manifest_document, tenant:, manifest_code: 45_002, transport_document_number: '78002', calculated_distance_km: 300)
    end

    it 'plots the whole last month while the totals keep only the period' do
      expect(Atua::TransportDocument.count).to eq(2)
      expect(dashboard.total).to have_attributes(trips_count: 1, gross: Money.from_cents(400_000))
      expect(dashboard.history_period).to eq(Date.new(2026, 5, 1)..Date.new(2026, 10, 31))
      expect(dashboard.monthly_data.first[:data]['Out/2026']).to eq(10_000.0)
    end
  end

  context 'with documents issued over the last weeks' do
    let!(:third_week) { create(:atua_transport_document, tenant:, freight_cents: 300_000, issued_at: Time.zone.local(2026, 10, 20, 9)) }

    before do
      create(:atua_transport_document, tenant:, freight_cents: 400_000, issued_at: Time.zone.local(2026, 10, 27, 9))
      create(:atua_transport_document, tenant:, freight_cents: 100_000, issued_at: Time.zone.local(2026, 8, 1, 9))
      create(:atua_transport_document, tenant:, freight_cents: 900_000, issued_at: Time.zone.local(2026, 11, 2, 9))
    end

    it 'plots the last five weeks, from Sunday to Saturday, by the issue date of the documents' do
      gross = dashboard.weekly_data.first

      expect(Atua::TransportDocument.count).to eq(4)
      expect(dashboard.weekly_history_period).to eq(Date.new(2026, 9, 27)..Date.new(2026, 10, 31))
      expect(gross[:name]).to eq('Frete bruto')
      expect(gross[:data].keys).to eq(%w[27/09 04/10 11/10 18/10 25/10])
      expect(gross[:data].values_at('18/10', '25/10')).to eq([3_000.0, 4_000.0])
      expect(gross[:data].values.sum).to eq(7_000.0)
      expect(dashboard.monthly_data.first[:data].values_at('Ago/2026', 'Out/2026')).to eq([1_000.0, 7_000.0])
    end

    it 'marks only the weeks with documents as billed' do
      expect(dashboard.billed_weeks.select { |_week, billed| billed }.keys).to eq([Date.new(2026, 10, 18), Date.new(2026, 10, 25)])
    end

    it 'sums a billed week and lists its documents' do
      row = dashboard.week_row('2026-10-18')

      expect(row).to have_attributes(period: Date.new(2026, 10, 18)..Date.new(2026, 10, 24), label: '18/10', gross: Money.from_cents(300_000))
      expect(dashboard.history_freights(row.period)).to eq([third_week])
    end

    it 'finds no week outside the chart or without documents' do
      expect(dashboard.week_row('2026-10-11')).to be_nil
      expect(dashboard.week_row('2026-09-20')).to be_nil
      expect(dashboard.week_row('2026-10-19')).to be_nil
    end
  end

  context 'with a document issued late at night on the last day of the month' do
    before do
      create(:atua_manifest, tenant:, code: 41_010, plate: 'RVR2C34', trip_started_at: Time.zone.local(2026, 11, 1, 8))
      create(:atua_transport_document, tenant:, number: '74010', freight_cents: 300_000, issued_at: Time.zone.local(2026, 10, 31, 23, 30),
                                       posted_on: Date.new(2026, 11, 2))
      create(:atua_manifest_document, tenant:, manifest_code: 41_010, transport_document_number: '74010', calculated_distance_km: 150)
    end

    it 'keeps the document and its trip in the local day it was issued' do
      expect(dashboard.total).to have_attributes(trips_count: 1, gross: Money.from_cents(300_000), loaded_km: BigDecimal('150'))
    end
  end

  context 'with documents of excluded issuers' do
    subject(:dashboard) do
      described_class.new(tenant.atua_transport_documents.without_issuers(tenant.excluded_issuers.select(:code)),
                          manifests: tenant.atua_manifests, dimension:, period: october)
    end

    before do
      create(:excluded_issuer, tenant:, code: 6190)
      create(:atua_manifest, tenant:, code: 45_001, plate: 'RVR6G78', trip_started_at: Time.zone.local(2026, 9, 14, 8))
      create(:atua_manifest, tenant:, code: 45_002, plate: 'RVR6G78', trip_started_at: Time.zone.local(2026, 10, 6, 8))
      create(:atua_transport_document, tenant:, number: '78001', issuer_code: 6001, freight_cents: 700_000, plate: 'RVR6G78',
                                       issued_at: Time.zone.local(2026, 9, 13, 16))
      create(:atua_transport_document, tenant:, number: '78002', issuer_code: 6190, freight_cents: 900_000, plate: 'RVR6G78')
      create(:atua_transport_document, tenant:, number: '78003', issuer_code: 6001, freight_cents: 400_000, plate: 'RVR6G78')
      create(:atua_transport_document, tenant:, number: '4267', document_kind: 'ce', issuer_code: 6190, freight_cents: 1_657_920,
                                       issued_at: Time.zone.local(2026, 8, 25, 10), posted_on: Date.new(2026, 10, 2))
      create(:atua_transport_document, tenant:, number: '4300', document_kind: 'ce', issuer_code: 6190, freight_cents: 500_000,
                                       issued_at: Time.zone.local(2026, 9, 3, 10), posted_on: Date.new(2026, 9, 4))
      create(:atua_manifest_document, tenant:, manifest_code: 45_001, transport_document_number: '78001', calculated_distance_km: 400)
      create(:atua_manifest_document, tenant:, manifest_code: 45_001, transport_document_number: '78002', calculated_distance_km: 400)
      create(:atua_manifest_document, tenant:, manifest_code: 45_002, transport_document_number: '78003', calculated_distance_km: 300)
    end

    it 'leaves them out of the monthly evolution' do
      expect(dashboard.gross).to eq(Money.from_cents(400_000))
      expect(dashboard.monthly_data).to eq(
        [
          { name: 'Frete bruto',
            data: { 'Mai/2026' => 0.0, 'Jun/2026' => 0.0, 'Jul/2026' => 0.0, 'Ago/2026' => 0.0, 'Set/2026' => 7_000.0,
                    'Out/2026' => 4_000.0 } },
          { name: 'Frete líquido',
            data: { 'Mai/2026' => 0.0, 'Jun/2026' => 0.0, 'Jul/2026' => 0.0, 'Ago/2026' => 0.0, 'Set/2026' => 7_000.0,
                    'Out/2026' => 4_000.0 } },
        ],
      )
      expect(Atua::TransportDocument.count).to eq(5)
    end
  end

  context 'with trips of one truck hauling different trailers and drivers with long names' do
    let!(:grouped_taker) do
      create(:atua_customer, tenant:, code: 7300,
                             customer_group: create(:customer_group, tenant:, name: '100815-LARANJEIRAS DO SUL II GERACAO DISTRIBUIDA SPE LTDA'))
    end

    before do
      create(:atua_manifest, tenant:, code: 46_001, plate: 'RVR7K11', trip_started_at: Time.zone.local(2026, 10, 3, 8))
      create(:atua_manifest, tenant:, code: 46_002, plate: 'RVR7K11', trip_started_at: Time.zone.local(2026, 10, 13, 8))
      create(:atua_manifest, tenant:, code: 46_003, plate: 'RVR7K22', trip_started_at: Time.zone.local(2026, 10, 14, 8))
      create(:atua_transport_document, tenant:, number: '79001', freight_cents: 800_000, plate: 'RVR7K11', trailer_plate: 'RVR9A01',
                                       driver_code: 40, driver_name: 'LUIS HENRIQUE DOS SANTOS COSTA', taker_code: 7300)
      create(:atua_transport_document, tenant:, number: '79002', freight_cents: 600_000, plate: 'RVR7K11', trailer_plate: 'RVR9A02',
                                       driver_code: 41, driver_name: 'LUIS HENRIQUE DA SILVA COSTA')
      create(:atua_transport_document, tenant:, number: '79003', freight_cents: 300_000, plate: 'RVR7K22', driver_code: 42,
                                       driver_name: 'EDISON LEITE GOMES')
      create(:atua_manifest_document, tenant:, manifest_code: 46_001, transport_document_number: '79001', calculated_distance_km: 400)
      create(:atua_manifest_document, tenant:, manifest_code: 46_002, transport_document_number: '79002', calculated_distance_km: 300)
      create(:atua_manifest_document, tenant:, manifest_code: 46_003, transport_document_number: '79003', calculated_distance_km: 200)
    end

    it 'groups the trips by the truck plate whatever trailer it hauls' do
      expect(Atua::TransportDocument.count).to eq(3)
      expect(dashboard.rows.map { |row| [row.label, row.trips_count, row.gross.cents] })
        .to eq([['RVR7K11', 2, 1_400_000], ['RVR7K22', 1, 300_000]])
    end

    context 'when grouped by driver' do
      let(:dimension) { 'driver' }

      it 'abbreviates the middle names on the bars, keeping in full the names that would look alike, and the full names on the rows' do
        expect(dashboard.rows.map(&:label)).to eq(['LUIS HENRIQUE DOS SANTOS COSTA', 'LUIS HENRIQUE DA SILVA COSTA', 'EDISON LEITE GOMES'])
        expect(dashboard.ranking_data.first[:data])
          .to eq('LUIS HENRIQUE DOS SANTOS COSTA' => 8_000.0, 'LUIS HENRIQUE DA SILVA COSTA' => 6_000.0, 'EDISON L. GOMES' => 3_000.0)
      end

      context 'with drivers that have a display name' do
        before do
          create(:driver, tenant:, code: 42, display_name: 'EDISON LEITE')
          create(:driver, tenant:, code: 40, display_name: nil)
          create(:driver, tenant: create(:tenant, name: 'Outra Ltda', trade_name: 'Outra'), code: 41, display_name: 'OUTRO NOME')
        end

        it 'labels the rows and the bars with the display name in full' do
          expect(dashboard.rows.map(&:label)).to eq(['LUIS HENRIQUE DOS SANTOS COSTA', 'LUIS HENRIQUE DA SILVA COSTA', 'EDISON LEITE'])
          expect(dashboard.ranking_data.first[:data])
            .to eq('LUIS HENRIQUE DOS SANTOS COSTA' => 8_000.0, 'LUIS HENRIQUE DA SILVA COSTA' => 6_000.0, 'EDISON LEITE' => 3_000.0)
        end
      end
    end

    context 'when grouped by customer group' do
      let(:dimension) { 'customer_group' }

      it 'drops the code and the company suffixes from the bars' do
        expect(dashboard.ranking_data.first[:data]).to eq('LARANJEIRAS S. I. G. DISTRIBUIDA' => 8_000.0, 'Sem grupo' => 9_000.0)
      end

      context 'with a group named by its terms' do
        let!(:grouped_taker) do
          create(:atua_customer, tenant:, code: 7300,
                                 customer_group: create(:customer_group, tenant:, name: 'CASA DO TRIGO', terms: ['CASA DO TRIGO']))
        end

        it 'keeps the name of the group in full on the bars' do
          expect(dashboard.ranking_data.first[:data]).to eq('CASA DO TRIGO' => 8_000.0, 'Sem grupo' => 9_000.0)
        end
      end
    end
  end

  context 'with trips of the truck and the driver left out of the charts' do
    before do
      create(:atua_manifest, tenant:, code: 47_001, plate: 'INT6R00', trip_started_at: Time.zone.local(2026, 10, 4, 8))
      create(:atua_manifest, tenant:, code: 47_002, plate: 'RVR5D44', trip_started_at: Time.zone.local(2026, 10, 6, 8))
      create(:atua_manifest, tenant:, code: 47_003, plate: 'RVR5D55', trip_started_at: Time.zone.local(2026, 10, 8, 8))
      create(:atua_manifest, tenant:, code: 47_004, plate: 'RVR5D66', trip_started_at: Time.zone.local(2026, 10, 9, 8))
      create(:atua_transport_document, tenant:, number: '80001', freight_cents: 900_000, plate: 'INT6R00', driver_code: 3,
                                       driver_name: 'JECI FERREIRA DE SOUZA JUNIOR')
      create(:atua_transport_document, tenant:, number: '80002', freight_cents: 700_000, plate: 'RVR5D44', driver_code: 3,
                                       driver_name: 'JECI FERREIRA DE SOUZA JUNIOR')
      create(:atua_transport_document, tenant:, number: '80003', freight_cents: 500_000, plate: 'RVR5D55', driver_code: 95,
                                       driver_name: 'JECI FERREIRA DE SOUZA')
      create(:atua_transport_document, tenant:, number: '80004', freight_cents: 300_000, plate: 'RVR5D66', driver_code: 50,
                                       driver_name: 'ANA LIMA')
      create(:atua_manifest_document, tenant:, manifest_code: 47_001, transport_document_number: '80001', calculated_distance_km: 400)
      create(:atua_manifest_document, tenant:, manifest_code: 47_002, transport_document_number: '80002', calculated_distance_km: 300)
      create(:atua_manifest_document, tenant:, manifest_code: 47_003, transport_document_number: '80003', calculated_distance_km: 200)
      create(:atua_manifest_document, tenant:, manifest_code: 47_004, transport_document_number: '80004', calculated_distance_km: 100)
    end

    it 'keeps the truck and the driver in the billing and leaves them out of the ranking chart' do
      expect(Atua::TransportDocument.count).to eq(4)
      expect(dashboard.rows.map { |row| [row.label, row.gross.cents] })
        .to eq([['INT6R00', 900_000], ['RVR5D44', 700_000], ['RVR5D55', 500_000], ['RVR5D66', 300_000]])
      expect(dashboard.total.gross).to eq(Money.from_cents(2_400_000))
      expect(dashboard.ranking_data.first[:data]).to eq('RVR5D44' => 7_000.0, 'RVR5D55' => 5_000.0, 'RVR5D66' => 3_000.0)
    end

    context 'when grouped by customer group' do
      let(:dimension) { 'customer_group' }

      it 'plots the same values as the table, including the trips of the excluded truck and driver' do
        row = dashboard.rows.first

        expect(row.gross).to eq(Money.from_cents(2_400_000))
        expect(dashboard.ranking_data).to eq(
          [
            { name: 'Frete bruto', data: { row.label => row.gross.to_f } },
            { name: 'Frete líquido', data: { row.label => row.net.to_f } },
          ],
        )
      end
    end

    context 'when grouped by driver' do
      let(:dimension) { 'driver' }

      it 'leaves the driver out of the ranking chart and labels the driver without admission on the bars only' do
        expect(dashboard.rows.map { |row| [row.label, row.gross.cents] })
          .to eq([['JECI FERREIRA DE SOUZA JUNIOR', 1_600_000], ['JECI FERREIRA DE SOUZA', 500_000], ['ANA LIMA', 300_000]])
        expect(dashboard.ranking_data.first[:data]).to eq('Sem Admissão' => 5_000.0, 'ANA LIMA' => 3_000.0)
      end

      context 'when the excluded drivers have a display name' do
        before do
          create(:driver, tenant:, code: 3, display_name: 'JECI JUNIOR')
          create(:driver, tenant:, code: 95, display_name: 'JECI')
        end

        it 'still leaves the driver out of the ranking chart and labels the driver without admission' do
          expect(Driver.count).to eq(2)
          expect(dashboard.rows.map { |row| [row.label, row.gross.cents] })
            .to eq([['JECI JUNIOR', 1_600_000], ['JECI', 500_000], ['ANA LIMA', 300_000]])
          expect(dashboard.ranking_data.first[:data]).to eq('Sem Admissão' => 5_000.0, 'ANA LIMA' => 3_000.0)
        end
      end
    end
  end

  context 'with a Usiminas export CT-e split between the fleet truck and the international plate' do
    let!(:manifest) { create(:atua_manifest, tenant:, code: 48_001, plate: 'TBR4J04', trip_started_at: Time.zone.local(2026, 10, 3, 8)) }
    let!(:export_document) do
      create(:atua_transport_document, tenant:, number: '75139', freight_cents: 3_300_000, plate: 'TBR4J04', driver_code: 40,
                                       driver_name: 'WILIAN LORENO')
    end
    let!(:national_document) do
      create(:atua_transport_document, tenant:, number: '75200', freight_cents: 500_000, plate: 'TBR4J04', driver_code: 40,
                                       driver_name: 'WILIAN LORENO')
    end

    before do
      create(:atua_manifest_document, tenant:, manifest_code: 48_001, transport_document_number: '75139', calculated_distance_km: 1_500)
      create(:freight_expense, tenant:, transport_document: export_document, amount_cents: 66_000)
      create(:freight_split, tenant:, transport_document: export_document, fleet_amount_cents: 1_500_000, international_amount_cents: 1_800_000)
    end

    it 'gives the truck the rate per ton and the international plate the rest, without changing the total' do
      expect(dashboard.row_for('TBR4J04')).to have_attributes(gross: Money.from_cents(2_000_000), net: Money.from_cents(1_970_000),
                                                              trips_count: 1, loaded_km: BigDecimal('1500'),
                                                              gross_per_km: Money.from_cents(1_000))
      expect(dashboard.row_for('INT6R01')).to have_attributes(gross: Money.from_cents(1_800_000), net: Money.from_cents(1_764_000),
                                                              trips_count: 0, loaded_km: 0)
      expect(dashboard.row_for('INT6R01')).not_to be_awaiting_manifest
      expect(dashboard.total).to have_attributes(gross: Money.from_cents(3_800_000), net: Money.from_cents(3_734_000))
    end

    it 'leaves the international plate out of the chart' do
      expect(dashboard.ranking_rows.map(&:key)).to eq(%w[TBR4J04])
    end

    it 'lists the split CT-e with the share of each row' do
      expect(dashboard.freight_lines_for('TBR4J04').map { |line| [line.transport_document.number, line.freight_cents, line.net_cents] })
        .to eq([['75139', 1_500_000, 1_470_000], ['75200', 500_000, 500_000]])
      expect(dashboard.freight_lines_for('INT6R01').map { |line| [line.transport_document.number, line.freight_cents, line.net_cents] })
        .to eq([['75139', 1_800_000, 1_764_000]])
    end

    context 'when grouped by driver' do
      let(:dimension) { 'driver' }

      it 'gives the truck driver the rate per ton and the international driver the rest' do
        expect(dashboard.row_for('40')).to have_attributes(gross: Money.from_cents(2_000_000))
        expect(dashboard.row_for('3')).to have_attributes(label: 'JECI FERREIRA DE SOUZA JUNIOR', gross: Money.from_cents(1_800_000))
      end
    end

    context 'when grouped by customer group' do
      let(:dimension) { 'customer_group' }

      it 'keeps the whole CT-e in its customer group' do
        expect(dashboard.rows.sum(&:gross)).to eq(Money.from_cents(3_800_000))
        expect(dashboard.rows.size).to eq(1)
      end

      it 'keeps the same gross and net per km in the freights list and in the detail' do
        row = dashboard.rows.first
        lines = dashboard.freight_lines_for(row.key)

        expect(lines.map { |line| [line.transport_document.number, line.freight_cents, line.gross_per_km] })
          .to eq([['75139', 3_300_000, Money.from_cents(1_000)], ['75200', 500_000, nil]])
        expect(Dashboard::FreightLine.gross_per_km(lines)).to eq(row.gross_per_km)
        expect(Dashboard::FreightLine.net_per_km(lines)).to eq(row.net_per_km)
        expect(row.gross_per_km).to eq(Money.from_cents(1_000))
      end
    end

    it 'leaves the per km of the international plate empty in its freights list' do
      line = dashboard.freight_lines_for('INT6R01').sole

      expect(line).to have_attributes(freight_cents: 1_800_000, gross_per_km: nil, net_per_km: nil)
    end

    it 'measures only the fleet share of the split CT-e in the history freights' do
      lines = dashboard.history_freight_lines(october)

      expect(Dashboard::FreightLine.gross_per_km(lines)).to eq(Money.from_cents(1_000))
      expect(dashboard.total.gross_per_km).to eq(Money.from_cents(1_000))
    end
  end

  describe 'month comparison' do
    subject(:comparison) do
      described_class.new(tenant.atua_transport_documents, manifests: tenant.atua_manifests, dimension: comparison_dimension, period:,
                                                           comparison: comparison_enabled, today:)
    end

    let(:period) { Date.new(2026, 11, 1)..Date.new(2026, 11, 30) }
    let(:today) { Date.new(2027, 3, 1) }
    let(:comparison_dimension) { 'customer_group' }
    let(:comparison_enabled) { true }

    describe '#previous_period' do
      {
        'a whole month of 30 days' => [Date.new(2026, 11, 1)..Date.new(2026, 11, 30), :month, Date.new(2026, 10, 1)..Date.new(2026, 10, 31)],
        'a whole month of 31 days' => [Date.new(2026, 10, 1)..Date.new(2026, 10, 31), :month, Date.new(2026, 9, 1)..Date.new(2026, 9, 30)],
        'march' => [Date.new(2026, 3, 1)..Date.new(2026, 3, 31), :month, Date.new(2026, 2, 1)..Date.new(2026, 2, 28)],
        'january' => [Date.new(2027, 1, 1)..Date.new(2027, 1, 31), :month, Date.new(2026, 12, 1)..Date.new(2026, 12, 31)],
        'the first days of a month' => [Date.new(2026, 10, 1)..Date.new(2026, 10, 15), :month, Date.new(2026, 9, 1)..Date.new(2026, 9, 15)],
        'a week from sunday to saturday' => [Date.new(2026, 11, 22)..Date.new(2026, 11, 28), :week, Date.new(2026, 11, 15)..Date.new(2026, 11, 21)],
        'a week across two months' => [Date.new(2026, 10, 25)..Date.new(2026, 10, 31), :week, Date.new(2026, 10, 18)..Date.new(2026, 10, 24)],
        'a week across two years' => [Date.new(2026, 12, 27)..Date.new(2027, 1, 2), :week, Date.new(2026, 12, 20)..Date.new(2026, 12, 26)],
        'a free interval' => [Date.new(2026, 11, 5)..Date.new(2026, 11, 18), :period, Date.new(2026, 10, 22)..Date.new(2026, 11, 4)],
        'a single day' => [Date.new(2026, 11, 18)..Date.new(2026, 11, 18), :period, Date.new(2026, 11, 17)..Date.new(2026, 11, 17)],
        'seven days that do not start on sunday' => [Date.new(2026, 11, 23)..Date.new(2026, 11, 29), :period,
                                                     Date.new(2026, 11, 16)..Date.new(2026, 11, 22)],
      }.each do |description, (current, unit, previous)|
        context "with #{description}" do
          let(:period) { current }

          it "compares with the previous #{unit}" do
            expect(comparison.comparison_unit).to eq(unit)
            expect(comparison.previous_period).to eq(previous)
          end
        end
      end

      {
        'the month in progress' => [Date.new(2026, 12, 1)..Date.new(2026, 12, 31), Date.new(2026, 12, 13), :month,
                                    Date.new(2026, 12, 1)..Date.new(2026, 12, 13), Date.new(2026, 11, 1)..Date.new(2026, 11, 13)],
        'the month in progress on its last but one day' => [Date.new(2026, 3, 1)..Date.new(2026, 3, 31), Date.new(2026, 3, 30), :month,
                                                            Date.new(2026, 3, 1)..Date.new(2026, 3, 30), Date.new(2026, 2, 1)..Date.new(2026, 2, 28)],
        'the week in progress' => [Date.new(2026, 11, 22)..Date.new(2026, 11, 28), Date.new(2026, 11, 25), :week,
                                   Date.new(2026, 11, 22)..Date.new(2026, 11, 25), Date.new(2026, 11, 15)..Date.new(2026, 11, 18)],
        'a free interval in progress' => [Date.new(2026, 11, 5)..Date.new(2026, 11, 18), Date.new(2026, 11, 10), :period,
                                          Date.new(2026, 11, 5)..Date.new(2026, 11, 10), Date.new(2026, 10, 22)..Date.new(2026, 10, 27)],
        'a month that ends today' => [Date.new(2026, 11, 1)..Date.new(2026, 11, 30), Date.new(2026, 11, 30), :month,
                                      Date.new(2026, 11, 1)..Date.new(2026, 11, 30), Date.new(2026, 10, 1)..Date.new(2026, 10, 31)],
      }.each do |description, (current, reference_date, unit, compared, previous)|
        context "with #{description}" do
          let(:period) { current }
          let(:today) { reference_date }

          it "compares the same days of the previous #{unit}" do
            expect(comparison.comparison_unit).to eq(unit)
            expect(comparison.compared_period).to eq(compared)
            expect(comparison.previous_period).to eq(previous)
          end
        end
      end
    end

    context 'with customer groups billed in both months, only in one of them and before the previous month' do
      def create_group_document(code, issued_on, freight_cents)
        create(:atua_transport_document, tenant:, taker_code: code, freight_cents:, posted_on: issued_on, issued_at: issued_on.in_time_zone.change(hour: 23))
      end

      before do
        { 'ARCELOR' => 7101, 'PANORAMA' => 7102, 'NOVA' => 7103, 'PERDIDA' => 7104 }.each do |name, code|
          create(:atua_customer, tenant:, code:, customer_group: create(:customer_group, tenant:, name:))
        end

        create_group_document(7101, Date.new(2026, 11, 2), 3_237_080)
        create_group_document(7101, Date.new(2026, 10, 31), 2_510_000)
        create_group_document(7101, Date.new(2026, 9, 30), 9_000_000)
        create_group_document(7102, Date.new(2026, 11, 30), 1_004_490)
        create_group_document(7102, Date.new(2026, 10, 1), 1_580_000)
        create_group_document(7103, Date.new(2026, 11, 10), 100_000)
        create_group_document(7104, Date.new(2026, 10, 15), 300_000)
      end

      it 'compares the gross freight of each group with the same period of the previous month' do
        expect(comparison).to be_comparison
        expect(comparison.rows.map { |row| [row.label, row.gross.cents, row.previous_gross.cents, row.variation] }).to eq(
          [
            ['ARCELOR', 3_237_080, 2_510_000, BigDecimal('29.0')],
            ['PANORAMA', 1_004_490, 1_580_000, BigDecimal('-36.4')],
            ['NOVA', 100_000, 0, nil],
            ['PERDIDA', 0, 300_000, BigDecimal('-100.0')],
          ],
        )
        expect(comparison.total).to have_attributes(gross: Money.from_cents(4_341_570), previous_gross: Money.from_cents(4_390_000),
                                                    variation: BigDecimal('-1.1'))
      end

      it 'plots only the groups billed in the current period, with the variation next to each name' do
        expect(comparison.comparison_ranking_data).to eq(
          [
            { name: 'Mês atual', data: { 'ARCELOR (+29,0%)' => 32_370.8, 'PANORAMA (-36,4%)' => 10_044.9, 'NOVA (novo)' => 1000.0 } },
            { name: 'Mês passado', data: { 'ARCELOR (+29,0%)' => 25_100.0, 'PANORAMA (-36,4%)' => 15_800.0, 'NOVA (novo)' => 0.0 } },
          ],
        )
      end

      it 'sorts by the previous gross and by the variation' do
        expect(comparison.sorted_rows('variation', 'asc').map(&:label)).to eq(%w[PERDIDA PANORAMA ARCELOR NOVA])
        expect(comparison.sorted_rows('previous_gross', 'desc').map(&:label)).to eq(%w[ARCELOR PANORAMA PERDIDA NOVA])
      end

      context 'when the period is a week' do
        let(:period) { Date.new(2026, 11, 1)..Date.new(2026, 11, 7) }

        before do
          create_group_document(7101, Date.new(2026, 10, 25), 1_000_000)
          create_group_document(7102, Date.new(2026, 10, 30), 2_000_000)
        end

        it 'compares the gross freight of each group with the previous week' do
          expect(comparison.rows.map { |row| [row.label, row.gross.cents, row.previous_gross.cents] }).to eq(
            [['ARCELOR', 3_237_080, 3_510_000], ['PANORAMA', 0, 2_000_000]],
          )
          expect(comparison.comparison_ranking_data.pluck(:name)).to eq(['Semana atual', 'Semana passada'])
        end
      end

      context 'when the month is still in progress' do
        let(:today) { Date.new(2026, 11, 10) }

        it 'compares the gross freight of each group with the same days of the previous month' do
          expect(comparison).to be_in_progress
          expect(comparison.rows.map { |row| [row.label, row.gross.cents, row.previous_gross.cents, row.variation] }).to eq(
            [
              ['ARCELOR', 3_237_080, 0, nil],
              ['PANORAMA', 1_004_490, 1_580_000, BigDecimal('-36.4')],
              ['NOVA', 100_000, 0, nil],
            ],
          )
          expect(comparison.total).to have_attributes(previous_gross: Money.from_cents(1_580_000))
        end
      end

      context 'when the comparison is turned off' do
        let(:comparison_enabled) { false }

        it 'lists only the current period without the previous gross' do
          expect(comparison).not_to be_comparison
          expect(comparison.rows.map { |row| [row.label, row.previous_gross] }).to eq([['ARCELOR', nil], ['PANORAMA', nil], ['NOVA', nil]])
          expect(comparison.total.previous_gross).to be_nil
        end
      end

      context 'when grouped by another dimension' do
        let(:comparison_dimension) { 'vehicle' }

        it 'does not compare' do
          expect(comparison).not_to be_comparison
          expect(comparison.rows.map(&:previous_gross)).to all(be_nil)
        end
      end
    end
  end
end
