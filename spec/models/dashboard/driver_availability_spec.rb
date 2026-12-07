require 'rails_helper'

RSpec.describe Dashboard::DriverAvailability do
  subject(:availability) { described_class.new(tenant:, date: '2026-11-25') }

  let(:tenant) { create(:tenant) }
  let(:driver_position) { create(:job_position, tenant:, area_type: 'driver') }

  around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

  def create_driver(name, code, **attributes)
    create(:employee, tenant:, name:, legal_id: nil, job_position: driver_position, driver: create(:driver, tenant:, code:), **attributes)
  end

  def create_trip(driver_code, **attributes)
    manifest = create(:atua_manifest, tenant:, **attributes)
    document = create(:atua_transport_document, tenant:, driver_code:)
    create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number)
    manifest
  end

  context 'with drivers in every situation' do
    let!(:traveling) { create_driver('ANA VIAGEM', 501) }
    let!(:resting) { create_driver('BRUNO FOLGA', 502) }
    let!(:sick) { create_driver('CARLA AFASTADA', 503) }
    let!(:on_vacation) { create_driver('DANIEL FERIAS', 504, admitted_on: Date.new(2025, 1, 5)) }
    let!(:free) { create_driver('EVA LIVRE', 505) }
    let!(:trip) { create_trip(501, trip_started_at: Time.zone.local(2026, 11, 23, 8), closed_at: nil) }

    before do
      create(:work_schedule_day, employee: resting, date: Date.new(2026, 11, 25))
      create(:work_schedule_day, :leave, employee: sick, date: Date.new(2026, 11, 25))
      create(:vacation, employee: on_vacation, start_on: Date.new(2026, 11, 20), end_on: Date.new(2026, 12, 9))
      create_trip(505, trip_started_at: Time.zone.local(2026, 11, 18, 8), closed_at: Time.zone.local(2026, 11, 21, 17))
    end

    it 'gives each driver the situation of the date' do
      rows = availability.rows(availability.employees.order(:name))

      expect(rows.map { |row| [row.employee.name, row.status] }).to eq(
        [['ANA VIAGEM', :trip], ['BRUNO FOLGA', :day_off], ['CARLA AFASTADA', :leave], ['DANIEL FERIAS', :vacation],
         ['EVA LIVRE', :available]],
      )
      expect(rows.first.trip).to eq(trip)
      expect(rows.last.last_trip_at).to eq(Time.zone.local(2026, 11, 21, 17))
    end

    it 'counts the drivers of each situation' do
      rows = availability.rows(availability.employees)

      expect(availability.counts(rows)).to eq(available: 1, trip: 1, day_off: 1, leave: 1, vacation: 1, total: 5)
    end

    it 'keeps only the drivers of the chosen situation' do
      rows = availability.rows(availability.employees)

      expect(availability.with_status(rows, 'trip').map(&:employee)).to eq([traveling])
      expect(availability.with_status(rows, 'unknown').size).to eq(5)
    end
  end

  context 'when a driver with a day off is on an open trip' do
    let!(:driver) { create_driver('ANA VIAGEM', 501) }

    before do
      create(:work_schedule_day, employee: driver, date: Date.new(2026, 11, 25))
      create_trip(501, trip_started_at: Time.zone.local(2026, 11, 23, 8), closed_at: nil)
    end

    it 'keeps the day off and flags the inconsistency' do
      row = availability.rows(availability.employees).first

      expect(row.status).to eq(:day_off)
      expect(row).to be_inconsistent
    end
  end

  context 'with employees who are not active drivers' do
    before do
      create_driver('ANA ATIVA', 501)
      create_driver('BRUNO INATIVO', 502, activated: false)
      create_driver('CARLA DEMITIDA', 503, dismissed_on: Date.new(2026, 11, 1))
      create_driver('DANIEL ADMITIDO DEPOIS', 504, admitted_on: Date.new(2026, 12, 1))
      create(:employee, tenant:, name: 'EVA ESCRITORIO', legal_id: nil, job_position: create(:job_position, tenant:, area_type: 'administrative'))
      create(:employee, tenant: create(:tenant), name: 'FABIO OUTRA', legal_id: nil, job_position: create(:job_position, area_type: 'driver'))
    end

    it 'lists only the active drivers admitted by the date' do
      expect(availability.employees.map(&:name)).to eq(['ANA ATIVA'])
    end
  end

  context 'when drivers without an employee record are on a trip' do
    before do
      create_driver('ANA VIAGEM', 501)
      create(:excluded_driver, tenant:, code: 503)
      [501, 502, 503].each { |code| create_trip(code, trip_started_at: Time.zone.local(2026, 11, 23, 8), closed_at: nil) }
    end

    it 'counts only the unknown ones' do
      expect(availability.unlinked_on_trip_count).to eq(1)
    end
  end

  it 'maps the translated name of each situation to its key' do
    expect(described_class.statuses).to eq(
      'Disponível' => :available, 'Em viagem' => :trip, 'Folga' => :day_off, 'Afastamento' => :leave, 'Férias' => :vacation,
    )
  end

  it 'falls back to today with an invalid date' do
    expect(described_class.new(tenant:, date: 'invalid').date).to eq(Date.new(2026, 11, 25))
  end
end
