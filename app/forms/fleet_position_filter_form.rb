class FleetPositionFilterForm < BaseForm
  SHIPMENTS = %w[without with].freeze

  attribute :search, :string
  attribute :shipment, :string
  attribute :situation, :string
  attribute :macro_region_id, :integer
  attribute :truck_group_id, :integer

  class << self
    def shipments
      SHIPMENTS.index_by { |value| I18n.t(value, scope: 'fleet_positions.shipments') }
    end
  end

  def apply(rows)
    rows.select { |row| matches_search?(row) && matches_shipment?(row) && matches_situation?(row) && matches_group?(row) }
  end

  private

  def matches_search?(row)
    term = normalize(search)

    term.blank? || [row.plate, row.driver_name].any? { |value| normalize(value).include?(term) }
  end

  def matches_shipment?(row)
    SHIPMENTS.exclude?(shipment) || row.with_shipment? == (shipment == 'with')
  end

  def matches_situation?(row)
    Dashboard::FleetPositions::SITUATIONS.map(&:to_s).exclude?(situation) || row.situation.to_s == situation
  end

  def matches_group?(row)
    (macro_region_id.nil? || row.macro_region&.id == macro_region_id) && (truck_group_id.nil? || row.truck_group&.id == truck_group_id)
  end

  def normalize(value)
    I18n.transliterate(value.to_s).downcase.gsub(/[^a-z0-9]/, '')
  end
end
