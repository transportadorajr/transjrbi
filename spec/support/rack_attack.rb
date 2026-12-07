RSpec.configure do |config|
  config.around(:each, :rack_attack) do |example|
    Rack::Attack.reset!
    Admin::IpBlock.reset_cache
    Rack::Attack.enabled = true

    example.run
  ensure
    Rack::Attack.enabled = false
    Rack::Attack.reset!
    Admin::IpBlock.reset_cache
  end
end
