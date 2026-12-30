require 'rails_helper'

RSpec.describe Dashboard::Goals do
  let(:tenant) { create(:tenant) }
  let(:month) { Date.new(2026, 11, 1) }
  let(:own_fleet) { create(:own_fleet, tenant:, plates: %w[AJR4391 RHJ5A50 QWE1A23]) }
  let(:pace) { RevenueGoal::Pace.new(month, reference_date: Date.new(2026, 11, 10), holidays: {}) }

  def freight(plate, freight_cents, issued_at: Time.zone.local(2026, 11, 5, 10), **)
    create(:atua_transport_document, tenant:, plate:, freight_cents:, issued_at:, **)
  end

  def dashboard
    described_class.new(tenant.billable_freights, targets: RevenueGoal::Targets.new(tenant, month), pace:, vehicle_ownership: VehicleOwnership.for(own_fleet.tenant))
  end

  before do
    create(:atua_vehicle, tenant:, plate: 'QWE1A23')
    create(:revenue_goal, tenant:, month:, amount_cents: 10_000_000)
    create(:revenue_goal, :vehicle, tenant:, month:, plate: 'AJR4391', amount_cents: 1_000_000)
    create(:revenue_goal, :vehicle, tenant:, month:, plate: 'RHJ5A50', amount_cents: 2_000_000)
    freight('AJR4391', 600_000)
    freight('AJR4391', 300_000, issued_at: Time.zone.local(2026, 11, 9, 8))
    freight('RHJ5A50', 400_000)
    freight('XYZ9K87', 250_000)
    freight('AJR4391', 999_999, issued_at: Time.zone.local(2026, 10, 31, 23))
    freight('AJR4391', 888_888, canceled_at: Time.zone.local(2026, 11, 6))
  end

  it 'compares the company billing of the month with its goal' do
    company = dashboard.company

    expect(company.goal_cents).to eq(10_000_000)
    expect(company.realized_cents).to eq(1_550_000)
    expect(company.missing_cents).to eq(8_450_000)
    expect(company.ratio).to eq(BigDecimal('0.155'))
    expect(company.projected_cents).to eq(4_843_750)
    expect(company.status).to eq(:behind)
    expect(dashboard.required_daily_cents).to eq(497_059)
  end

  it 'ranks the own fleet by billing with the third party plates apart' do
    rows = dashboard.sorted_vehicle_rows(nil, nil)

    expect(rows.map { [it.key, it.goal_cents, it.realized_cents, it.missing_cents, it.status] }).to eq(
      [
        ['AJR4391', 1_000_000, 900_000, 100_000, :on_track],
        ['RHJ5A50', 2_000_000, 400_000, 1_600_000, :behind],
        ['QWE1A23', nil, 0, nil, nil],
      ],
    )
    expect(dashboard.third_party_row.realized_cents).to eq(250_000)
    expect(dashboard.vehicle_goals_cents).to eq(3_000_000)
  end

  it 'ranks the own fleet by status from on track to behind with the plates without goal last' do
    expect(dashboard.sorted_vehicle_rows('status', 'desc').map { [it.key, it.status] })
      .to eq([['AJR4391', :on_track], ['RHJ5A50', :behind], ['QWE1A23', nil]])
    expect(dashboard.sorted_vehicle_rows('status', 'asc').map(&:key)).to eq(%w[QWE1A23 RHJ5A50 AJR4391])
  end

  it 'tells the part of the company goal without a vehicle' do
    expect(dashboard.undistributed_goal_cents).to eq(7_000_000)

    tenant.revenue_goals.where(target_type: 'vehicle').delete_all

    expect(dashboard.undistributed_goal_cents).to be_nil
  end

  context 'with billing of an international plate and of an own vehicle out of the own fleet' do
    before do
      create(:atua_vehicle, tenant:, plate: 'ACT6E46', ownership: 'Próprio')
      freight('ACT6E46', 120_000, vehicle_ownership: 'Próprio')
      freight('INT6R00', 330_000)
    end

    it 'closes the vehicle rows with the billing of the month' do
      extra_rows = dashboard.vehicle_extra_rows

      expect(extra_rows.map { [it.label, it.realized_cents, it.plates] }).to eq(
        [['Terceiro', 250_000, []], ['Internacionais', 330_000, ['INT6R00']], ['Frota própria fora das metas', 120_000, ['ACT6E46']]],
      )
      expect((dashboard.vehicle_rows + extra_rows).sum(&:realized_cents)).to eq(dashboard.company.realized_cents)
    end
  end

  context 'with a freight without a plate' do
    before { freight(nil, 80_000) }

    it 'keeps it apart from the own vehicles and closes with the billing of the month' do
      expect(dashboard.vehicle_extra_rows.map { [it.label, it.realized_cents, it.plates] }).to eq([['Terceiro', 250_000, []], ['Sem placa', 80_000, []]])
      expect((dashboard.vehicle_rows + dashboard.vehicle_extra_rows).sum(&:realized_cents)).to eq(dashboard.company.realized_cents)
    end
  end

  context 'with a Usiminas export CT-e split between the fleet truck and the international plate' do
    before do
      document = freight('AJR4391', 3_300_000, trailer_plate: 'RHJ5A51')
      create(:freight_split, tenant:, transport_document: document, fleet_amount_cents: 1_500_000, international_amount_cents: 1_800_000)
    end

    it 'counts only the rate per ton for the truck and keeps the company total' do
      expect(dashboard.sorted_vehicle_rows(nil, nil).find { it.key == 'AJR4391' }.realized_cents).to eq(900_000 + 1_500_000)
      expect(dashboard.third_party_row.realized_cents).to eq(250_000)
      expect(dashboard.company.realized_cents).to eq(1_550_000 + 3_300_000)
    end

    it 'counts only the rate per ton for the trailer' do
      expect(RevenueGoal::Targets.new(tenant, month).billing(:trailers, tenant.billable_freights.where(trailer_plate: 'RHJ5A51')))
        .to eq('RHJ5A51' => 1_500_000)
    end
  end

  context 'with trailers in the own fleet' do
    let(:own_fleet) { create(:own_fleet, tenant:, plates: %w[AJR4391 RHJ5A50 QWE1A23 RHJ5A51 QWE1A24]) }

    before do
      create(:atua_vehicle, tenant:, plate: 'RHJ5A51', category: 'Carreta')
      create(:atua_vehicle, tenant:, plate: 'QWE1A24', category: 'Carreta')
      create(:revenue_goal, :trailer, tenant:, month:, plate: 'RHJ5A51', amount_cents: 500_000)
      freight('AJR4391', 450_000, trailer_plate: 'RHJ5A51')
      freight('RHJ5A50', 120_000, trailer_plate: 'TRC9X99')
    end

    it 'ranks the trailers by the billing of the trailer plate with the third party trailers apart' do
      rows = dashboard.sorted_vehicle_rows(nil, nil, section: :trailers)

      expect(rows.map { [it.key, it.goal_cents, it.realized_cents, it.cut, it.status] }).to eq(
        [
          ['RHJ5A51', 500_000, 450_000, { plate: 'RHJ5A51' }, :on_track],
          ['QWE1A24', nil, 0, { plate: 'QWE1A24' }, nil],
        ],
      )
      expect(dashboard.third_party_row(:trailers).realized_cents).to eq(120_000)
    end

    it 'keeps the trailers out of the truck ranking' do
      expect(dashboard.sorted_vehicle_rows(nil, nil).map(&:key)).to eq(%w[AJR4391 RHJ5A50 QWE1A23])
      expect(dashboard.company.realized_cents).to eq(2_120_000)
    end
  end

  it 'sorts the ranking by the goal achievement' do
    expect(dashboard.sorted_vehicle_rows('ratio', 'desc').map(&:key)).to eq(%w[AJR4391 RHJ5A50 QWE1A23])
    expect(dashboard.sorted_vehicle_rows('label', 'asc').map(&:key)).to eq(%w[AJR4391 QWE1A23 RHJ5A50])
  end

  it 'classifies a projection between 90% and 100% of the goal as attention' do
    row = described_class::Row.new(key: 'company', label: 'Transportadora', goal_cents: 1_000, realized_cents: 500, projected_cents: 950)

    expect(row.status).to eq(:attention)
  end

  it 'points the gauge to the projection and falls back to the realized share without a projection' do
    projected = described_class::Row.new(key: 'company', label: 'Transportadora', goal_cents: 1_000, realized_cents: 500, projected_cents: 950)
    unprojected = described_class::Row.new(key: 'company', label: 'Transportadora', goal_cents: 1_000, realized_cents: 500, projected_cents: nil)

    expect(projected.gauge_ratio).to eq(BigDecimal('0.95'))
    expect(unprojected.gauge_ratio).to eq(BigDecimal('0.5'))
  end

  it 'splits the gauge in the status zones up to the end of the scale' do
    expect(described_class::GAUGE_ZONES).to eq(behind: BigDecimal('0.9'), attention: BigDecimal('0.1'), on_track: BigDecimal('0.2'))
    expect(described_class::GAUGE_ZONES.values.sum).to eq(described_class::GAUGE_MAX)
    expect(described_class.gauge_data).to eq('Abaixo da meta' => 90.0, 'Atenção' => 10.0, 'No ritmo' => 20.0)
  end

  context 'with the customer group and region goals and the week' do
    let(:usiminas) { create(:customer_group, tenant:, name: 'USIMINAS') }
    let(:arcelor) { create(:customer_group, tenant:, name: 'ARCELOR') }
    let(:usiminas_customer) { create(:atua_customer, tenant:, name: 'USIMINAS IPATINGA', customer_group: usiminas) }
    let(:arcelor_customer) { create(:atua_customer, tenant:, name: 'ARCELOR JUIZ DE FORA', customer_group: arcelor) }
    let(:region) { create(:macro_region, tenant:, name: 'VALE DO AÇO/MG') }
    let!(:gerdau) { create(:customer_group, tenant:, name: 'GERDAU') }
    let(:week) { RevenueGoal::Week.new(Date.new(2026, 11, 10), goals: tenant.revenue_goals.to_a, holidays: {}) }

    def dashboard_with_breakdowns
      described_class.new(tenant.billable_freights, targets: RevenueGoal::Targets.new(tenant, month), pace:, vehicle_ownership: VehicleOwnership.for(own_fleet.tenant), week:)
    end

    before do
      create(:macro_region, tenant:, name: 'BAHIA', state: 'BA')
      create(:revenue_goal, :customer_group, tenant:, month:, customer_group: usiminas, amount_cents: 5_000_000)
      create(:revenue_goal, :region, tenant:, month:, macro_region: region, amount_cents: 5_000_000)
      freight('AJR4391', 700_000, taker_code: usiminas_customer.code, origin_macro_region: region)
      freight('RHJ5A50', 100_000, issued_at: Time.zone.local(2026, 11, 9, 9), taker_code: arcelor_customer.code)
    end

    it 'compares the billing of each customer group with its goal in the month and in the week' do
      rows = dashboard_with_breakdowns.breakdown_rows(:customer_groups)

      expect(rows.map { [it.label, it.goal_cents, it.realized_cents, it.week_goal_cents, it.week_realized_cents, it.cut] }).to eq(
        [
          ['USIMINAS', 5_000_000, 700_000, 1_200_000, 0, { customer_group_id: usiminas.id }],
          ['ARCELOR', nil, 100_000, nil, 100_000, { customer_group_id: arcelor.id }],
          ['GERDAU', nil, 0, nil, 0, { customer_group_id: gerdau.id }],
        ],
      )
      expect(rows.first.week_ratio).to eq(0)
      expect(dashboard_with_breakdowns.breakdown_extra_row(:customer_groups))
        .to have_attributes(label: 'Sem grupo de clientes', realized_cents: 1_550_000, week_realized_cents: 300_000, cut: nil)
    end

    it 'keeps only the rows with a goal for the gauges' do
      expect(dashboard_with_breakdowns.gauge_rows(:customer_groups).map(&:label)).to eq(['USIMINAS'])
      expect(dashboard_with_breakdowns.gauge_rows(:regions).map(&:label)).to eq(['VALE DO AÇO/MG'])
    end

    it 'compares the billing of each origin macro region with its goal' do
      rows = dashboard_with_breakdowns.breakdown_rows(:regions)

      expect(rows.map { [it.label, it.goal_cents, it.realized_cents, it.week_goal_cents, it.cut] }).to eq(
        [['VALE DO AÇO/MG', 5_000_000, 700_000, 1_200_000, { macro_region_id: region.id }]],
      )
      expect(dashboard_with_breakdowns.breakdown_extra_row(:regions))
        .to have_attributes(label: 'Sem macro região', realized_cents: 1_650_000, cut: { macro_region_id: MacroRegion::OTHERS })
    end

    context 'with an inactive customer group and an inactive region that billed in the month' do
      let(:serra_dourada) { create(:customer_group, tenant:, name: 'SERRA DOURADA', activated_at: nil) }
      let(:serra_dourada_customer) { create(:atua_customer, tenant:, name: 'SERRA DOURADA LTDA', customer_group: serra_dourada) }
      let(:closed_region) { create(:macro_region, tenant:, name: 'NORTE/MG', activated_at: nil) }

      before do
        create(:customer_group, tenant:, name: 'RADRI', activated_at: nil)
        create(:macro_region, tenant:, name: 'SUL/BA', activated_at: nil)
        freight('RHJ5A50', 66_611, taker_code: serra_dourada_customer.code, origin_macro_region: closed_region)
      end

      it 'lists the inactive customer group with billing so the rows add up to the company billing' do
        dashboard = dashboard_with_breakdowns
        rows = dashboard.breakdown_rows(:customer_groups)

        expect(rows.map { [it.label, it.realized_cents, it.inactive?, it.cut] }).to eq(
          [
            ['USIMINAS', 700_000, false, { customer_group_id: usiminas.id }],
            ['ARCELOR', 100_000, false, { customer_group_id: arcelor.id }],
            ['SERRA DOURADA', 66_611, true, { customer_group_id: serra_dourada.id }],
            ['GERDAU', 0, false, { customer_group_id: gerdau.id }],
          ],
        )
        expect(rows.sum(&:realized_cents) + dashboard.breakdown_extra_row(:customer_groups).realized_cents).to eq(dashboard.company.realized_cents)
      end

      it 'lists the inactive region with billing so the rows add up to the company billing' do
        dashboard = dashboard_with_breakdowns
        rows = dashboard.breakdown_rows(:regions)

        expect(rows.map { [it.label, it.realized_cents, it.inactive?] }).to eq([['VALE DO AÇO/MG', 700_000, false], ['NORTE/MG', 66_611, true]])
        expect(rows.sum(&:realized_cents) + dashboard.breakdown_extra_row(:regions).realized_cents).to eq(dashboard.company.realized_cents)
      end
    end

    it 'sums the company billing of the week against the week goal' do
      company = dashboard_with_breakdowns.company

      expect(company.week_goal_cents).to eq(2_400_000)
      expect(company.week_realized_cents).to eq(400_000)
      expect(company.week_missing_cents).to eq(2_000_000)
      expect(company.week_partial_goal?).to be(false)
    end
  end

  it 'does not compute the attainment of a week whose goal misses one of its months' do
    row = described_class::Row.new(key: 'company', label: 'Transportadora', goal_cents: nil, realized_cents: 0, projected_cents: nil,
                                   week_goal_cents: 400_000, week_realized_cents: 500_000, week_months_without_goal: [Date.new(2026, 12, 1)])

    expect(row.week_partial_goal?).to be(true)
    expect(row.week_ratio).to be_nil
    expect(row.week_missing_cents).to be_nil
  end

  it 'accumulates the billing and the goal day by day for the chart' do
    realized, expected = dashboard.chart_data

    expect(realized[:data].keys).to eq((1..10).map { format('%02d/11', it) })
    expect(realized[:data]['04/11']).to eq(0.0)
    expect(realized[:data]['05/11']).to eq(12_500.0)
    expect(realized[:data]['10/11']).to eq(15_500.0)
    expect(expected[:data].size).to eq(30)
    expect(expected[:data]['02/11']).to eq(4_000.0)
    expect(expected[:data]['30/11']).to eq(100_000.0)
  end

  it 'compares the billing of each day of the month with the goal of the day' do
    rows = dashboard.day_rows

    expect(dashboard.daily_goal_cents).to eq(400_000)
    expect(rows.map { [it.date.day, it.goal_cents, it.realized_cents, it.difference_cents, it.status] }).to eq(
      [
        [10, 400_000, 0, -400_000, :in_progress],
        [9, 400_000, 300_000, -100_000, :missed],
        [8, nil, 0, nil, :no_goal],
        [7, 400_000, 0, -400_000, :missed],
        [6, 400_000, 0, -400_000, :missed],
        [5, 400_000, 1_250_000, 850_000, :hit],
        [4, 400_000, 0, -400_000, :missed],
        [3, 400_000, 0, -400_000, :missed],
        [2, 400_000, 0, -400_000, :missed],
        [1, nil, 0, nil, :no_goal],
      ],
    )
    expect(dashboard.days_hit_count).to eq(1)
    expect(dashboard.days_closed_count).to eq(7)
  end

  it 'counts the goal of today as hit once the billing of the day reaches it' do
    freight('AJR4391', 400_000, issued_at: Time.zone.local(2026, 11, 10, 9))

    expect(dashboard.day_rows.first.status).to eq(:hit)
    expect(dashboard.days_hit_count).to eq(2)
    expect(dashboard.days_closed_count).to eq(8)
  end

  it 'leaves a holiday without a goal of the day' do
    holiday = create(:holiday, tenant:, date: Date.new(2026, 11, 2))
    pace = RevenueGoal::Pace.new(month, reference_date: Date.new(2026, 11, 10), holidays: { holiday.date => holiday })
    goals = described_class.new(tenant.billable_freights, targets: RevenueGoal::Targets.new(tenant, month), pace:, vehicle_ownership: VehicleOwnership.for(own_fleet.tenant))

    expect(goals.daily_goal_cents).to eq(416_667)
    expect(goals.day_rows.find { it.date.day == 2 }.status).to eq(:no_goal)
  end

  it 'has no days without the goal of the company' do
    tenant.revenue_goals.delete_all

    expect(dashboard.daily_goal_cents).to be_nil
    expect(dashboard.day_rows).to be_empty
  end

  it 'has no day in progress in a closed month' do
    pace = RevenueGoal::Pace.new(month, reference_date: Date.new(2026, 12, 2), holidays: {})
    goals = described_class.new(tenant.billable_freights, targets: RevenueGoal::Targets.new(tenant, month), pace:, vehicle_ownership: VehicleOwnership.for(own_fleet.tenant))

    expect(goals.day_rows.size).to eq(30)
    expect(goals.day_rows.map(&:status)).not_to include(:in_progress)
  end

  it 'has no third party row without the vehicle ownership' do
    tenant.revenue_goals.delete_all
    goals = described_class.new(tenant.billable_freights, targets: RevenueGoal::Targets.new(tenant, month), pace:, vehicle_ownership: nil)

    expect(goals.third_party_row).to be_nil
    expect(goals.vehicle_rows).to be_empty
    expect(goals.required_daily_cents).to be_nil
  end
end
