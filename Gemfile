source "https://rubygems.org"

gem "rails", "~> 8.1.2"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"

# Auth: SSO pusat Nathara (Model B final). Devise/devise-jwt/rotp/net-ldap
# DIMATIKAN TOTAL (kill-list K-1/K-2/K-4/K-5). Verifikasi JWT RS256 via `jwt`
# (JWKS prod, cache 10 mnt) di Sso::TokenVerifier.
gem "jwt", "~> 3.0"
# QUARANTINE fase-1 (K-3): HANYA untuk ApiKey mesin yang lama (bcrypt digest).
# DILARANG untuk password user (password user DIMATIKAN total). Tahap-2 KILL
# setelah rotasi paksa semua kunci bcrypt -> sha256-only.
gem "bcrypt", "~> 3.1" # ApiKey hashes keys with BCrypt directly

# Multi-tenancy
gem "acts_as_tenant", "~> 1.0"

# Tree structure for locations
gem "ancestry", "~> 4.0"

# Soft delete for assets
gem "discard", "~> 1.4"

# QR code generation
gem "rqrcode", "~> 2.2"

# Work order state machine
gem "aasm", "~> 5.5"

# Audit trail for work order state changes
gem "paper_trail", "~> 15.0"

# Authorization
gem "pundit", "~> 2.4"

# CORS
gem "rack-cors"

# Rate limiting
gem "rack-attack", "~> 6.7"

# Security headers
gem "secure_headers", "~> 7.0"

# Background jobs
gem "sidekiq", "~> 7.3"
# Sidekiq 7.3 calls TimedStack#pop(timeout), which connection_pool 3 no longer accepts: its scheduled-job poller dies
# at start-up and no retry or delayed job ever runs. Remove this when Sidekiq is upgraded to 8.
gem "connection_pool", "< 3"
gem "sidekiq-scheduler", "~> 5.0"
gem "redis", "~> 5.0"

# IoT / MQTT
gem "mqtt", "~> 0.6"

# File storage (ActiveStorage + MinIO/S3)
gem "image_processing", "~> 1.2"
gem "aws-sdk-s3", require: false

# Pagination
gem "pagy", "~> 9.0"

# PDF generation
gem "prawn", "~> 2.5"
gem "prawn-table", "~> 0.2"

# PDF text extraction (AI features)
gem "pdf-reader", "~> 2.12"

# AI (Anthropic Claude API — official SDK, gem renamed from the community
# "anthropic" gem at v1.0.0; the community gem now lives at "ruby-anthropic")
gem "anthropic", "~> 1.0"

# API serialization
gem "blueprinter", "~> 1.1"

# JSON schema / validation
gem "jsonapi-serializer", "~> 2.2"

# Structured logging
gem "lograge", "~> 0.14"

# API documentation
gem "rswag-api", "~> 2.16"
gem "rswag-ui",  "~> 2.16"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Windows tzinfo
gem "tzinfo-data", platforms: %i[ windows jruby ]

group :development do
  gem "bullet", "~> 8.0"   # N+1 query detection
end

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "brakeman", require: false
  gem "bundler-audit", require: false
  gem "rubocop-rails",  require: false
  gem "rubocop-rspec",  require: false
  gem "rswag-specs",    "~> 2.16"
end

group :test do
  gem "rspec-rails",                "~> 7.0"
  gem "factory_bot_rails",          "~> 6.4"
  gem "faker",                      "~> 3.4"
  gem "shoulda-matchers",           "~> 6.4"
  gem "database_cleaner-active_record", "~> 2.2"
  gem "simplecov",                  require: false
  gem "pundit-matchers",            "~> 3.1"
  gem "webmock",                    "~> 3.24"
end

# rotp DIMATIKAN (K-4): 2FA ikut IdP prod (SSO pusat), bukan TOTP lokal.
gem "web-push", "~> 3.1"

# net-ldap DIMATIKAN (K-5): direktori perusahaan bukan SSO Nathara.
