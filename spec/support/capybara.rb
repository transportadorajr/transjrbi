require 'capybara/rails'
require 'capybara/cuprite'

Capybara.server = :puma, { Silent: true }
Capybara.javascript_driver = :cuprite
Capybara.default_max_wait_time = 10
Capybara.disable_animation = true
Capybara.save_path = 'tmp'
Capybara.app_host = "http://#{Rails.application.config.x.logistics_host}"
Capybara.always_include_port = true
Capybara.register_driver(:cuprite) do |app|
  Capybara::Cuprite::Driver.new(app, window_size: [1920, 1080], headless: ENV['INSPECTOR'].blank?, timeout: 30,
                                     process_timeout: 60, browser_options: { 'no-sandbox': nil },
                                     url_blacklist: [%r{\Ahttps://fonts\.googleapis\.com/}, %r{\Ahttps://fonts\.gstatic\.com/}])
end

module CapybaraHelpers
  def use_mobile_screen(width: 390, height: 844)
    page.current_window.resize_to(width, height)
  end

  def within_modal(selector, &)
    expect(page).to have_css("#{selector}:focus-within")
    within(selector, &)
  end
end

module AdminHelpers
  def sign_in_admin(admin_user, password: 'Senha123!')
    visit admin_login_path
    fill_in 'E-mail', with: admin_user.email
    fill_in 'Senha', with: password
    click_on 'Entrar'
    expect(page).to have_css('[role="alert"]')
  end
end

RSpec.configure do |config|
  config.include CapybaraHelpers, type: :feature
  config.include AdminHelpers, :admin, type: :feature

  config.around(:each, :admin, type: :feature) do |example|
    original_app_host = Capybara.app_host
    original_always_include_port = Capybara.always_include_port
    Capybara.app_host = "http://#{Rails.application.config.x.admin_host}"
    Capybara.always_include_port = true

    example.run
  ensure
    Capybara.app_host = original_app_host
    Capybara.always_include_port = original_always_include_port
  end

  config.around(:each, :maintenance, type: :feature) do |example|
    original_app_host = Capybara.app_host
    Capybara.app_host = "http://#{Rails.application.config.x.maintenance_host}"

    example.run
  ensure
    Capybara.app_host = original_app_host
  end

  config.around(:each, :app, type: :feature) do |example|
    original_app_host = Capybara.app_host
    Capybara.app_host = "http://#{Rails.application.config.x.app_host}"

    example.run
  ensure
    Capybara.app_host = original_app_host
  end

  config.around(:each, :hr, type: :feature) do |example|
    original_app_host = Capybara.app_host
    Capybara.app_host = "http://#{Rails.application.config.x.hr_host}"

    example.run
  ensure
    Capybara.app_host = original_app_host
  end

  config.around(:each, :docs, type: :feature) do |example|
    original_app_host = Capybara.app_host
    Capybara.app_host = "http://#{Rails.application.config.x.docs_host}"

    example.run
  ensure
    Capybara.app_host = original_app_host
  end
end
