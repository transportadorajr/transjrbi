require 'rails_helper'

RSpec.describe DriverAvailabilitiesHelper do
  let(:employee) { build(:employee, name: 'ANA') }
  let(:city) { build(:city, name: 'Ipatinga', state: 'MG') }

  def row(status, trip: nil, entry: nil, vacation: nil, last_trip_at: nil)
    Dashboard::DriverAvailability::Row.new(employee:, status:, trip:, entry:, vacation:, last_trip_at:)
  end

  describe '#driver_availability_detail' do
    it 'describes a day off with and without the city' do
      expect(helper.driver_availability_detail(row(:day_off, entry: build(:work_schedule_day, city:)))).to eq('Folga em Ipatinga/MG')
      expect(helper.driver_availability_detail(row(:day_off, entry: build(:work_schedule_day, city: nil)))).to eq('Folga lançada')
    end

    it 'gives the return date of a vacation' do
      vacation = build(:vacation, start_on: Date.new(2026, 11, 20), end_on: Date.new(2026, 12, 9))

      expect(helper.driver_availability_detail(row(:vacation, vacation:))).to eq('Retorna em 10/12/2026')
    end

    it 'gives the last closed trip of an available driver' do
      expect(helper.driver_availability_detail(row(:available, last_trip_at: Time.zone.local(2026, 11, 21, 17))))
        .to eq('Última viagem encerrada em 21/11/2026')
      expect(helper.driver_availability_detail(row(:available))).to eq('Sem viagem encerrada')
    end
  end

  describe '#driver_availability_status_tag' do
    it 'flags a day off during an open trip' do
      tag = helper.driver_availability_status_tag(row(:day_off, trip: build(:atua_manifest), entry: build(:work_schedule_day)))

      expect(tag).to include('Folga', 'MDF-e em aberto')
    end

    it 'shows only the situation of a driver on a trip' do
      tag = helper.driver_availability_status_tag(row(:trip, trip: build(:atua_manifest)))

      expect(tag).to include('Em viagem')
      expect(tag).not_to include('MDF-e em aberto')
    end
  end
end
