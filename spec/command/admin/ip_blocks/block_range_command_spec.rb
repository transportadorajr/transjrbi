require 'rails_helper'

RSpec.describe Admin::IpBlocks::BlockRangeCommand do
  let(:now) { Time.zone.local(2026, 12, 7, 10) }

  before do
    travel_to(now)
    Admin::IpBlock.reset_cache
  end

  context 'when the range was never blocked' do
    it 'blocks the /24 range of the IP for one hour' do
      expect { described_class.call('200.150.10.25', 51) }.to change(Admin::IpBlock, :count).by(1)

      ip_block = Admin::IpBlock.last
      expect(ip_block.ip_range_cidr).to eq('200.150.10.0/24')
      expect(ip_block.last_ip.to_s).to eq('200.150.10.25')
      expect(ip_block.requests_count).to eq(51)
      expect(ip_block.blocks_count).to eq(1)
      expect(ip_block.blocked_until).to eq(now + 1.hour)
      expect(Admin::IpBlock.blocked_ip?('200.150.10.200')).to be(true)
    end

    it 'blocks the /64 range of an IPv6 address' do
      described_class.call('2804:14c:65:1a2b:9:8:7:6', 51)

      expect(Admin::IpBlock.last.ip_range_cidr).to eq('2804:14c:65:1a2b::/64')
    end
  end

  context 'when the range is already blocked' do
    let!(:ip_block) { create(:admin_ip_block, ip_range: '200.150.10.0/24', blocked_until: now + 30.minutes) }

    it 'keeps the existing block' do
      expect { described_class.call('200.150.10.99', 80) }.not_to change(Admin::IpBlock, :count)

      expect(ip_block.reload.blocked_until).to eq(now + 30.minutes)
      expect(ip_block.blocks_count).to eq(1)
      expect(ip_block.requests_count).to eq(51)
    end
  end

  context 'when the range blocked before was released' do
    let!(:expired) { create(:admin_ip_block, :expired, ip_range: '200.150.10.0/24') }
    let!(:unblocked) { create(:admin_ip_block, :unblocked, ip_range: '200.150.11.0/24') }

    it 'blocks it again for one hour and counts the new block' do
      expect do
        described_class.call('200.150.10.7', 60)
        described_class.call('200.150.11.7', 55)
      end.not_to change(Admin::IpBlock, :count)

      expect(expired.reload).to have_attributes(blocked_until: now + 1.hour, blocks_count: 2, requests_count: 60)
      expect(expired.last_ip.to_s).to eq('200.150.10.7')
      expect(unblocked.reload).to have_attributes(blocked_until: now + 1.hour, blocks_count: 2, unblocked_at: nil)
    end
  end
end
