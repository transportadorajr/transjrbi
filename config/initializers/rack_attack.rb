Rack::Attack.enabled = !Rails.env.test?
Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new

Rack::Attack.safelist('healthcheck, assets and private network') do |request|
  address = Admin::IpBlock.parse_ip(request.ip)

  request.path == '/up' || request.path.start_with?('/assets/') || address.nil? || address.private? || address.loopback?
end

Rack::Attack.blocklist('blocked ip ranges') do |request|
  Admin::IpBlock.blocked_ip?(request.ip)
end

Rails.application.config.after_initialize do
  Rack::Attack.throttle('requests by ip', limit: Admin::IpBlock::REQUESTS_LIMIT, period: Admin::IpBlock::PERIOD, &:ip)
end

Rack::Attack.blocklisted_responder = ->(_request) do
  [403, { 'content-type' => 'text/plain; charset=utf-8' }, [I18n.t('rack_attack.blocked')]]
end

Rack::Attack.throttled_responder = ->(_request) do
  [429, { 'content-type' => 'text/plain; charset=utf-8', 'retry-after' => Admin::IpBlock::BLOCK_DURATION.to_i.to_s },
   [I18n.t('rack_attack.throttled')]]
end

ActiveSupport::Notifications.subscribe('throttle.rack_attack') do |*, payload|
  request = payload[:request]

  Rails.error.handle do
    Admin::IpBlocks::BlockRangeCommand.call(request.ip, request.env['rack.attack.match_data'][:count])
  end
end
