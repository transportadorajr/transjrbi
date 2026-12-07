require 'rails_helper'

RSpec.describe Admin::IpBlocks::PurgeExpiredCommand do
  context 'with blocks that ended more and less than 30 days ago' do
    let!(:recent) { create(:admin_ip_block, blocked_until: 29.days.ago) }

    before { create_list(:admin_ip_block, 2, blocked_until: 31.days.ago) }

    it 'deletes only the blocks that ended more than 30 days ago' do
      expect { described_class.call }.to change(Admin::IpBlock, :count).by(-2)

      expect(Admin::IpBlock.all).to eq([recent])
    end

    it 'does nothing when run again' do
      described_class.call

      expect(described_class.call).to eq(0)
      expect(Admin::IpBlock.count).to eq(1)
    end
  end
end
