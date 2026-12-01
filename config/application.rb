require_relative "boot"

require "rails"
# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Fixflow
  class Application < Rails::Application
    config.load_defaults 8.1
    config.autoload_lib(ignore: %w[assets tasks])
    config.api_only = true

    # Uploaded files are served under /api, which the dev proxy and both nginx configs already forward.
    config.active_storage.routes_prefix = "/api/v1/storage"
    # A link to a stored photo or document works for a week, not for ever, so one that ends up in a log or a forwarded
    # message stops working. The pages ask for fresh links each time they load.
    config.active_storage.urls_expire_in = 7.days

    config.time_zone = "UTC"

    # English is the language everything is first written in; a language with a gap shows the English for it. Another
    # language is a file in config/locales (see docs/translating.md).
    config.i18n.default_locale = :en
    config.i18n.fallbacks = [:en]

    config.active_job.queue_adapter = :sidekiq

    # Sesi aplikasi SSO ("uams-sso", signed cookie) butuh cookie middleware
    # (api_only strips session middleware by default). Auth lokal/Devise
    # DIMATIKAN total — tidak ada lagi session_store untuk Devise.
    config.middleware.use ActionDispatch::Cookies

    # Rack::Attack middleware for rate limiting
    config.middleware.use Rack::Attack
  end
end
