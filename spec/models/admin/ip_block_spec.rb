require 'rails_helper'

RSpec.describe Admin::IpBlock do
  before { described_class.reset_cache }

  describe '.range_for' do
    it 'masks an IPv4 address to its /24 range' do
      range = described_class.range_for('200.150.10.25')

      expect([range.to_s, range.prefix]).to eq(['200.150.10.0', 24])
    end

    it 'masks an IPv6 address to its /64 range' do
      range = described_class.range_for('2804:14c:65:1a2b:9:8:7:6')

      expect([range.to_s, range.prefix]).to eq(['2804:14c:65:1a2b::', 64])
    end
  end

  context 'with active, expired and unblocked ranges' do
    let!(:active) { create(:admin_ip_block, ip_range: '200.150.10.0/24') }
    let!(:expired) { create(:admin_ip_block, :expired, ip_range: '200.150.11.0/24') }
    let!(:unblocked) { create(:admin_ip_block, :unblocked, ip_range: '200.150.12.0/24') }

    it 'lists only the active ranges as active' do
      expect(described_class.active).to eq([active])
      expect(described_class.inactive).to contain_exactly(expired, unblocked)
    end

    it 'filters by status' do
      expect(described_class.by_status('blocked')).to eq([active])
      expect(described_class.by_status('expired')).to eq([expired])
      expect(described_class.by_status('unblocked')).to eq([unblocked])
      expect(described_class.by_status('')).to contain_exactly(active, expired, unblocked)
    end

    it 'finds the range covering an IP' do
      expect(described_class.by_ip('200.150.11.200')).to eq([expired])
      expect(described_class.by_ip('201.1.1.1')).to be_empty
      expect(described_class.by_ip('not an ip')).to be_empty
    end

    it 'blocks only the IPs inside an active range' do
      expect(described_class.blocked_ip?('200.150.10.254')).to be(true)
      expect(described_class.blocked_ip?('200.150.11.1')).to be(false)
      expect(described_class.blocked_ip?('200.150.12.1')).to be(false)
      expect(described_class.blocked_ip?('2804:14c::1')).to be(false)
      expect(described_class.blocked_ip?('invalid')).to be(false)
    end

    it 'tells the status of each range' do
      expect([active, expired, unblocked].map(&:status)).to eq(%w[blocked expired unblocked])
    end
  end

  context 'with an IPv6 range' do
    before { create(:admin_ip_block, ip_range: '2804:14c:65:1a2b::/64', last_ip: '2804:14c:65:1a2b::1') }

    it 'blocks the IPs of the same /64' do
      expect(described_class.blocked_ip?('2804:14c:65:1a2b:ffff::9')).to be(true)
      expect(described_class.blocked_ip?('2804:14c:65:1a2c::9')).to be(false)
    end
  end

  describe '#validate_unblock' do
    context 'with a blocked range' do
      let!(:ip_block) { create(:admin_ip_block, ip_range: '200.150.10.0/24') }

      it 'unblocks it and lets its IPs in right away' do
        expect(described_class.blocked_ip?('200.150.10.1')).to be(true)

        freeze_time do
          expect(ip_block.validate_unblock).to be(true)
          expect(ip_block.reload.unblocked_at).to eq(Time.current)
        end

        expect(described_class.blocked_ip?('200.150.10.1')).to be(false)
      end
    end

    context 'with an expired range' do
      let!(:ip_block) { create(:admin_ip_block, :expired) }

      it 'refuses to unblock it' do
        expect(ip_block.validate_unblock).to be_nil
        expect(ip_block.errors.full_messages).to eq(['Esta faixa de IP não está bloqueada.'])
        expect(ip_block.reload.unblocked_at).to be_nil
      end
    end
  end
end
