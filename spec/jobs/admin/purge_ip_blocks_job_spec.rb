require 'rails_helper'

RSpec.describe Admin::PurgeIpBlocksJob do
  it 'deletes the blocks that ended more than 30 days ago' do
    create(:admin_ip_block, blocked_until: 31.days.ago)
    recent = create(:admin_ip_block)

    described_class.perform_now

    expect(Admin::IpBlock.all).to eq([recent])
  end

  it 'is scheduled every day at 3h50' do
    expect(GoodJob.configuration.cron.fetch(:admin_ip_blocks).slice(:cron, :class))
      .to eq(cron: '50 3 * * * America/Sao_Paulo', class: 'Admin::PurgeIpBlocksJob')
  end
end
