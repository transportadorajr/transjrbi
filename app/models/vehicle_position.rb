class VehiclePosition < ApplicationRecord
  BASE_REFERENCE = /\Aem base\b/i
  MOVING_STATUS = 'M'.freeze
  OUTDATED_AFTER = 2.hours
  CITY_AND_STATE = /(?:\A|, )(?<city>[^,]+) - (?<state>[A-Z]{2})\z/

  belongs_to :tenant

  validates :plate, :synced_at, presence: true
  validates :plate, uniqueness: { scope: :tenant_id }

  def remaining_km
    (remaining_distance_meters / 1000.0).round if remaining_distance_meters
  end

  def at_base?
    reference.to_s.match?(BASE_REFERENCE)
  end

  def moving?
    movement_status == MOVING_STATUS
  end

  def outdated?
    recorded_at.nil? || recorded_at < OUTDATED_AFTER.ago
  end

  def city
    city_and_state && city_and_state[:city]
  end

  def state
    city_and_state && city_and_state[:state]
  end

  private

  def city_and_state
    address.to_s.match(CITY_AND_STATE)
  end
end

# == Schema Information
#
# Table name: vehicle_positions
#
#  id                        :bigint           not null, primary key
#  address                   :string
#  driver_name               :string
#  estimated_arrival_at      :datetime
#  gerensat_driver_code      :bigint
#  gerensat_trip_code        :bigint
#  gerensat_vehicle_code     :bigint
#  ignition                  :string
#  latitude                  :float
#  logistic_status           :string
#  longitude                 :float
#  movement_status           :string
#  plate                     :string           not null
#  recorded_at               :datetime
#  reference                 :string
#  remaining_distance_meters :bigint
#  speed                     :integer
#  synced_at                 :datetime         not null
#  created_at                :datetime         not null
#  updated_at                :datetime         not null
#  tenant_id                 :bigint           not null
#
# Indexes
#
#  index_vehicle_positions_on_tenant_id_and_plate  (tenant_id,plate) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (tenant_id => tenants.id)
#
