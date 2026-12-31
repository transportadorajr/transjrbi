require 'rails_helper'

RSpec.describe Evolution::UpdateConnectionCommand do
  let!(:instance) { create(:evolution_instance) }

  before { allow(Evolution::NotifyDisconnectionCommand).to receive(:call) }

  def update(state, second = 0, reason: 200)
    described_class.call(instance, 'date_time' => "2026-12-21T10:00:#{format('%02d', second)}.000Z", 'data' => { 'state' => state, 'statusReason' => reason })
  end

  it 'does not alert while the QR code is still being read' do
    update('connecting', 1)
    update('refused', 2)

    expect(instance.reload).to have_attributes(connection_status_type: 'closed', connection_lost_at: nil)
    expect(Evolution::NotifyDisconnectionCommand).not_to have_received(:call)
    expect(Evolution::CheckReconnectionJob).not_to have_been_enqueued
  end

  it 'keeps since when the connection has the same status' do
    update('open', 1)
    changed_at = instance.reload.connection_changed_at
    travel(1.minute) { update('open', 2) }

    expect(instance.reload.connection_changed_at).to eq(changed_at)
  end

  context 'when the connection was open' do
    before { update('open', 1) }

    it 'alerts once when it closes' do
      update('close', 2, reason: 401)
      update('close', 3, reason: 401)

      expect(instance.reload).to be_connection_closed
      expect(Evolution::NotifyDisconnectionCommand).to have_received(:call).with(instance, reason: '401').once
    end

    it 'schedules a single check of the reconnection' do
      freeze_time do
        update('connecting', 2)
        update('connecting', 3)

        expect(instance.reload).to have_attributes(connection_status_type: 'connecting', connection_lost_at: Time.current)
        expect(Evolution::CheckReconnectionJob).to have_been_enqueued.with(instance, instance.connection_lost_at).at(5.minutes.from_now).once
      end
      expect(Evolution::NotifyDisconnectionCommand).not_to have_received(:call)
    end

    it 'forgets the drop when it reconnects' do
      update('connecting', 2)
      update('open', 3)

      expect(instance.reload).to have_attributes(connection_status_type: 'open', connection_lost_at: nil)
    end

    it 'alerts when it closes while reconnecting' do
      update('connecting', 2)
      update('close', 3, reason: 401)

      expect(Evolution::NotifyDisconnectionCommand).to have_received(:call).once
    end

    it 'ignores an event older than the last one' do
      update('open', 5)
      update('connecting', 4)

      expect(instance.reload).to be_connection_open
      expect(Evolution::CheckReconnectionJob).not_to have_been_enqueued
    end
  end
end
