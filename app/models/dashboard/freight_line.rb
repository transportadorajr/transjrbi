module Dashboard
  FreightLine = Data.define(:transport_document, :loaded_km, :freight_cents, :net_cents, :measured_freight_cents, :measured_net_cents) do
    delegate :issued_at, to: :transport_document

    class << self
      def gross_per_km(lines)
        per_km_of(lines, &:measured_freight_cents)
      end

      def net_per_km(lines)
        per_km_of(lines, &:measured_net_cents)
      end

      def per_km(cents, distance)
        Money.from_cents((cents.to_d / distance).round(0, BigDecimal::ROUND_HALF_UP)) if distance&.positive?
      end

      private

      def per_km_of(lines, &)
        measured = lines.select(&:measured?)

        per_km(measured.sum(&), measured.sum(BigDecimal('0'), &:loaded_km))
      end
    end

    def initialize(transport_document:, loaded_km:, freight_cents: transport_document.freight_cents, net_cents: transport_document.net_cents,
                   measured_freight_cents: freight_cents, measured_net_cents: net_cents)
      super
    end

    def freight
      Money.from_cents(freight_cents)
    end

    def measured?
      loaded_km.to_d.positive?
    end

    def gross_per_km
      self.class.per_km(measured_freight_cents, loaded_km)
    end

    def net_per_km
      self.class.per_km(measured_net_cents, loaded_km)
    end
  end
end
