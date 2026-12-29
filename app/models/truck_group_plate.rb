class TruckGroupPlate < ApplicationRecord
  belongs_to :truck_group, inverse_of: :plate_periods, touch: true

  validates :plate, presence: true
  validates :ended_on, comparison: { greater_than_or_equal_to: :started_on }, allow_nil: true, if: :started_on?

  scope :latest_first, -> { order(arel_table[:ended_on].desc.nulls_first, :plate, :id) }

  class << self
    def issued_condition(documents, periods)
      always, dated = periods.partition(&:unlimited?)
      always_condition = documents[:plate].in(always.map(&:plate).uniq)

      dated.map { |period| period.issued_condition(documents) }.reduce(always_condition) { |condition, other| condition.or(other) }
    end
  end

  def covers?(date)
    period.cover?(date || Date.current)
  end

  def overlaps?(other)
    plate == other.plate && period.overlap?(other.period)
  end

  def unlimited?
    started_on.nil? && ended_on.nil?
  end

  def period
    started_on..ended_on
  end

  def issued_condition(documents)
    issued_at = documents[:issued_at]
    bounds = [(issued_at.gteq(started_on.beginning_of_day) if started_on), (issued_at.lt(ended_on.next_day.beginning_of_day) if ended_on)]
    issued = issued_at.not_eq(nil).and(bounds.compact.reduce(:and))
    issued = issued.or(issued_at.eq(nil)) if covers?(Date.current)

    documents[:plate].eq(plate).and(issued)
  end
end

# == Schema Information
#
# Table name: truck_group_plates
#
#  id             :bigint           not null, primary key
#  ended_on       :date
#  plate          :string           not null
#  started_on     :date
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  truck_group_id :bigint           not null
#
# Indexes
#
#  index_truck_group_plates_on_truck_group_id_and_plate  (truck_group_id,plate)
#
# Foreign Keys
#
#  fk_rails_...  (truck_group_id => truck_groups.id) ON DELETE => cascade
#
