require 'rails_helper'

describe 'Blocking IP ranges that flood the app with requests', :rack_attack do
  let(:now) { Time.zone.local(2026, 12, 7, 10, 0, 0) }

  before { travel_to(now) }

  def request_from(ip, path = new_user_session_path, times: 1)
    page.driver.header('X-Forwarded-For', ip)
    times.times { visit path }
  end

  context 'when an IP makes more than 50 requests in one second' do
    scenario 'answers 429, blocks its /24 range and refuses the range with 403' do
      request_from('200.150.10.25', times: 50)
      expect(page.status_code).to eq(200)

      expect { request_from('200.150.10.25') }.to change(Admin::IpBlock, :count).by(1)
      expect(page.status_code).to eq(429)
      expect(page).to have_text('Muitas requisições em pouco tempo. Seu acesso foi bloqueado temporariamente.')
      expect(page.response_headers['Retry-After']).to eq('3600')

      ip_block = Admin::IpBlock.last
      expect(ip_block.ip_range_cidr).to eq('200.150.10.0/24')
      expect(ip_block.last_ip.to_s).to eq('200.150.10.25')
      expect(ip_block.requests_count).to eq(51)
      expect(ip_block.blocked_until).to eq(now + 1.hour)

      travel 1.second
      request_from('200.150.10.25')
      expect(page.status_code).to eq(403)
      expect(page).to have_text('Acesso bloqueado temporariamente por excesso de requisições. Tente novamente mais tarde.')

      request_from('200.150.10.200')
      expect(page.status_code).to eq(403)

      request_from('200.150.11.1')
      expect(page.status_code).to eq(200)
    end
  end

  context 'with a blocked range' do
    before { create(:admin_ip_block, ip_range: '200.150.10.0/24', blocked_until: now + 10.minutes) }

    scenario 'keeps answering the healthcheck to the range' do
      request_from('200.150.10.25', '/up')

      expect(page.status_code).to eq(200)
    end

    scenario 'lets the range in again when the block ends' do
      request_from('200.150.10.25')
      expect(page.status_code).to eq(403)

      travel 11.minutes
      Admin::IpBlock.reset_cache
      request_from('200.150.10.25')

      expect(page.status_code).to eq(200)
    end
  end

  context 'when the requests come from the private network' do
    scenario 'never throttles them' do
      expect { request_from('10.0.1.7', times: 60) }.not_to change(Admin::IpBlock, :count)

      expect(page.status_code).to eq(200)
    end
  end
end
