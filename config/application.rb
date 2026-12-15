require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Transjrbi
  APP_SUBDOMAIN = 'app'.freeze
  ADMIN_SUBDOMAIN = 'admin'.freeze
  MAINTENANCE_SUBDOMAIN = 'manutencao'.freeze
  HR_SUBDOMAIN = 'rh'.freeze
  LOGISTICS_SUBDOMAIN = 'logistica'.freeze
  DOCS_SUBDOMAIN = 'docs'.freeze

  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.eager_load_paths << Rails.root.join("extras")

    # Idioma e fuso horário padrão
    config.i18n.available_locales = %i[pt-BR en]
    config.i18n.default_locale = :'pt-BR'
    config.time_zone = 'America/Sao_Paulo'

    # Jobs em segundo plano com GoodJob (PostgreSQL)
    config.active_job.queue_adapter = :good_job

    config.x.domain = ENV.fetch('APP_DOMAIN', 'localhost')
    config.x.app_host = "#{APP_SUBDOMAIN}.#{config.x.domain}"
    config.x.admin_host = "#{ADMIN_SUBDOMAIN}.#{config.x.domain}"
    config.x.maintenance_host = "#{MAINTENANCE_SUBDOMAIN}.#{config.x.domain}"
    config.x.hr_host = "#{HR_SUBDOMAIN}.#{config.x.domain}"
    config.x.logistics_host = "#{LOGISTICS_SUBDOMAIN}.#{config.x.domain}"
    config.x.docs_host = "#{DOCS_SUBDOMAIN}.#{config.x.domain}"
    config.action_dispatch.tld_length = config.x.domain.count('.')
  end
end
