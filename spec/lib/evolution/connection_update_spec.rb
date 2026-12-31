require 'rails_helper'

RSpec.describe Evolution::ConnectionUpdate do
  def status(state)
    described_class.cast('data' => { 'state' => state }).status
  end

  it 'reads the status, treating a refused QR code as closed' do
    expect(status('open')).to eq(:open)
    expect(status('connecting')).to eq(:connecting)
    expect(status('close')).to eq(:closed)
    expect(status('refused')).to eq(:closed)
    expect(status('other')).to be_nil
  end

  it 'reads the local time that the Evolution API marks as UTC' do
    update = described_class.cast('date_time' => '2026-12-21T10:00:00.123Z')

    expect(update.reported_at).to eq(Time.zone.local(2026, 12, 21, 10, 0, 0.123r))
    expect(described_class.cast({}).reported_at).to be_nil
  end

  it 'summarizes only the fields the connection needs' do
    payload = { 'apikey' => 'secret', 'date_time' => '2026-12-21T10:00:00.123Z', 'data' => { 'state' => 'close', 'statusReason' => 401, 'wuid' => '55' } }

    expect(Entity.serialize(described_class.cast(payload).summary(build_stubbed(:evolution_instance, id: 7))))
      .to eq('instanceId' => 7, 'date_time' => '2026-12-21T10:00:00.123Z', 'data' => { 'state' => 'close', 'statusReason' => '401' })
  end
end
