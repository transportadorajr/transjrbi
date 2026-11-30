require 'rails_helper'

RSpec.describe RevenueProjections::RefreshMemoryCommand do
  let(:tenant) { create(:tenant) }
  let(:at) { Time.zone.local(2026, 11, 11, 6) }

  def issue_regular_days(from, to, share: 1.0)
    (from..to).each do |date|
      next if date.sunday?

      create(:atua_transport_document, tenant:, issued_at: date.in_time_zone.change(hour: 10),
                                       freight_cents: ((date.saturday? ? 50_000 : 100_000) * share).round)
    end
  end

  context 'with history and an empty memory' do
    before { issue_regular_days(Date.new(2026, 8, 17), Date.new(2026, 11, 10)) }

    it 'consolidates the history, rebuilds the past forecasts, learns the factors and forecasts today' do
      described_class.call(tenant, at:)

      expect(tenant.revenue_projection_daily_totals.count).to eq(86)
      past = tenant.revenue_projection_day_forecasts.where(date: ...at.to_date)
      expect(past.count).to eq(58)
      expect(past.pluck(:backfilled).uniq).to eq([true])
      expect(past.with_actual.count).to eq(58)
      expect(tenant.revenue_projection_day_forecasts.find_by!(date: at.to_date)).to have_attributes(backfilled: false, forecast_cents: 100_000,
                                                                                                    actual_cents: nil)
      expect(tenant.revenue_projection_factors.count).to eq(12)
      expect(tenant.revenue_projection_factors.find_by!(factor_type: 'weekday_bias', wday: 3)).to have_attributes(value: 1, learned: true)
    end

    it 'does not duplicate the memory when run again on the same day' do
      described_class.call(tenant, at:)

      expect { described_class.call(tenant, at:) }
        .to not_change(RevenueProjection::DailyTotal, :count).and not_change(RevenueProjection::DayForecast, :count)
    end

    it 'reconstructs the snapshots of the days of last month and of this month before today and takes the snapshot of today' do
      described_class.call(tenant, at:)

      snapshots = tenant.revenue_projection_snapshots
      expect(snapshots.count).to eq(84)
      expect(snapshots.month.where(period_start: Date.new(2026, 10, 1)).pluck(:taken_on)).to eq((Date.new(2026, 10, 1)..Date.new(2026, 10, 31)).to_a)
      expect(snapshots.find_by!(period_type: 'month', taken_on: Date.new(2026, 10, 1)))
        .to have_attributes(period_end: Date.new(2026, 10, 31), realized_cents: 0, reconstructed: true)
      expect(snapshots.where(taken_on: ...at.to_date).pluck(:reconstructed).uniq).to eq([true])
      expect(snapshots.where(taken_on: at.to_date).pluck(:reconstructed)).to eq([false, false])
      expect(snapshots.find_by!(period_type: 'month', taken_on: Date.new(2026, 11, 1)))
        .to have_attributes(period_start: Date.new(2026, 11, 1), realized_cents: 0, projected_cents: 2_300_000)
      expect(snapshots.find_by!(period_type: 'week', taken_on: Date.new(2026, 11, 1)))
        .to have_attributes(period_start: Date.new(2026, 11, 1), period_end: Date.new(2026, 11, 7), realized_cents: 0, projected_cents: 550_000)
    end

    it 'does not reconstruct again the snapshots of the days already stored' do
      described_class.call(tenant, at:)

      expect { described_class.call(tenant, at: at + 1.day) }.to change(RevenueProjection::Snapshot, :count).by(2)
      expect(tenant.revenue_projection_snapshots.find_by!(period_type: 'month', taken_on: at.to_date).reconstructed).to be(false)
    end

    it 'reclassifies the days when a holiday is registered later' do
      described_class.call(tenant, at:)
      create(:holiday, tenant:, date: Date.new(2026, 10, 12), name: 'Nossa Senhora Aparecida')

      described_class.call(tenant, at: at + 1.day)

      expect(tenant.revenue_projection_daily_totals.find_by!(date: Date.new(2026, 10, 12)).day_type).to eq('weekday_holiday')
      expect(tenant.revenue_projection_day_forecasts.find_by!(date: Date.new(2026, 10, 12)).day_type).to eq('weekday_holiday')
    end
  end

  context 'with the months of the year before imported after the memory was built' do
    before do
      issue_regular_days(Date.new(2026, 8, 17), Date.new(2026, 11, 10))
      described_class.call(tenant, at:)
      issue_regular_days(Date.new(2025, 8, 18), Date.new(2025, 10, 31))
      issue_regular_days(Date.new(2025, 11, 1), Date.new(2025, 11, 30), share: 0.8)
    end

    it 'consolidates the imported months and rebuilds their forecasts after the warm-up of the block' do
      described_class.call(tenant, at: at + 1.day)

      totals = tenant.revenue_projection_daily_totals.where(date: ..Date.new(2025, 12, 31))
      expect(totals.minimum(:date)).to eq(Date.new(2025, 8, 18))
      expect(totals.maximum(:date)).to eq(Date.new(2025, 11, 30))
      expect(totals.count).to eq(105)
      forecasts = tenant.revenue_projection_day_forecasts.where(date: ..Date.new(2025, 12, 31))
      expect(forecasts.minimum(:date)).to eq(Date.new(2025, 9, 15))
      expect(forecasts.with_actual.count).to eq(forecasts.count)
      expect(tenant.revenue_projection_day_forecasts.where(date: Date.new(2026, 8, 17)...Date.new(2026, 9, 14)).count).to eq(0)
    end

    it 'learns the month of the year before and forecasts the same month of this year with it' do
      described_class.call(tenant, at: at + 1.day)

      expect(tenant.revenue_projection_month_factors.find_by!(month: Date.new(2025, 11, 1))).to have_attributes(value: BigDecimal('0.8'), learned?: true)
      expect(tenant.revenue_projection_day_forecasts.find_by!(date: Date.new(2026, 11, 12)))
        .to have_attributes(typical_cents: 100_000, factor: BigDecimal('0.8'), forecast_cents: 80_000)
    end

    it 'does not duplicate the imported months when run again' do
      described_class.call(tenant, at: at + 1.day)

      expect { described_class.call(tenant, at: at + 1.day) }
        .to not_change(RevenueProjection::DailyTotal, :count).and not_change(RevenueProjection::DayForecast, :count)
        .and not_change(RevenueProjection::MonthFactor, :count)
    end
  end

  it 'does nothing for a tenant without documents' do
    expect { described_class.call(tenant, at:) }.not_to change(RevenueProjection::DailyTotal, :count)
  end
end
