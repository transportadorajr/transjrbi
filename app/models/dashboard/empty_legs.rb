module Dashboard
  class EmptyLegs
    Region = Data.define(:name, :legs_count, :measured_count, :total_km) do
      def average_km
        (total_km / measured_count).round(2) if measured_count.positive?
      end
    end

    def initialize(empty_legs)
      @empty_legs = empty_legs.unscope(:order, :select)
    end

    def legs_count
      totals.first
    end

    def measured_count
      totals.second
    end

    def zero_km_count
      legs_count - measured_count
    end

    def total_km
      totals.last
    end

    def average_km
      (total_km / measured_count).round(2) if measured_count.positive?
    end

    def unmeasured_count
      @unmeasured_count ||= empty_legs.where.not(status_type: :calculated).count
    end

    def review_count
      @review_count ||= empty_legs.with_repeated_documents.count
    end

    def regions
      @regions ||= region_rows.map { |row| build_region(*row) }.sort_by { |region| [-region.total_km, region.name] }
    end

    private

    attr_reader :empty_legs

    def calculated
      empty_legs.calculated
    end

    def totals
      @totals ||= begin
        count, measured, sum = calculated.pick(Arel.sql('COUNT(*)'), Arel.sql('COUNT(*) FILTER (WHERE empty_legs.distance_km > 0)'),
                                               EmptyLeg.arel_table[:distance_km].sum)
        [count, measured, sum || BigDecimal('0')]
      end
    end

    def build_region(name, legs_count, measured_count, total_km)
      Region.new(name: name || I18n.t('empty_legs.index.no_macro_region'), legs_count:, measured_count:, total_km:)
    end

    def region_rows
      legs = calculated.select(EmptyLeg.loading_macro_region_name.as('region_name'), EmptyLeg.arel_table[:distance_km])

      EmptyLeg.unscoped.from(legs, :legs).group(Arel.sql('legs.region_name'))
        .pluck(Arel.sql('legs.region_name'), Arel.sql('COUNT(*)'), Arel.sql('COUNT(*) FILTER (WHERE legs.distance_km > 0)'), Arel.sql('SUM(legs.distance_km)'))
    end
  end
end
