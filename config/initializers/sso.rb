# SSO pusat Nathara — satu-satunya jalan masuk user (Model B final sentral-penuh).
#
# Login user HANYA via https://sso.nathara.ac.id/ (redirect murni, tanpa PKCE
# per-app, tanpa /api/auth/callback interim). Adapter ini memvalidasi handoff
# berupa JWT RS256 prod via JWKS resmi, lalu membuat sesi aplikasi sendiri.
#
# SEMUA nilai env-driven (SOP §7). Kontrak JWT (iss/aud/nama klaim) = SSOT PM
# Production. Kosong = fail-closed (503 jujur), DILARANG mengarang di kode.
module SsoConfig
  # Guard kanonis (exact-match, case-sensitive, default-deny):
  #   role == 'admin' AND scope == 'UAMS'
  APP_SCOPE = "UAMS".freeze
  ALLOWED_ROLES = %w[admin].freeze

  # Klaim peran yang dipetakan ke kolom users.role (whitelist; tak dikenal -> requester + audit).
  KNOWN_ROLES = %w[admin manager technician requester].freeze

  # Cookie sesi aplikasi (signed, httpOnly, Secure + SameSite=Lax).
  SESSION_COOKIE = "uams-sso".freeze

  # Umur sesi aplikasi: 12 jam, sliding maksimal 24 jam (tunable via env).
  SESSION_TTL = (ENV.fetch("SSO_SESSION_TTL_S", "43200").to_i rescue 43200)
  SESSION_MAX = (ENV.fetch("SSO_SESSION_MAX_S", "86400").to_i rescue 86400)

  def self.jwks_url = ENV["SUPABASE_JWKS_URL"].to_s.strip.presence
  def self.jwt_iss = ENV["SUPABASE_JWT_ISS"].to_s.strip.presence
  def self.jwt_aud = ENV["SUPABASE_JWT_AUD"].to_s.strip.presence
  def self.login_base_url = ENV.fetch("SSO_LOGIN_URL", "https://sso.nathara.ac.id").to_s.strip.chomp("/").presence || "https://sso.nathara.ac.id"
  def self.session_secret = ENV["UAMS_APP_SECRET"].to_s.presence
  def self.jwks_ttl_s = (ENV.fetch("SSO_JWKS_TTL_MS", "600000").to_i / 1000.0).ceil.clamp(60, 3600)
  def self.clock_skew_s = ENV.fetch("CLOCK_SKEW_S", "60").to_i.clamp(0, 600)
  def self.role_recheck_minutes = ENV.fetch("SSO_ROLE_RECHECK_MINUTES", "10").to_i.clamp(1, 120)

  # Nama klaim peran/scope di JWT prod (SSOT PM Production; default pola umum Supabase).
  # Mendukung path bertitik, mis. "app_metadata.role".
  def self.role_claim = ENV.fetch("SSO_ROLE_CLAIM", "role").to_s.strip.presence || "role"
  def self.scope_claim = ENV.fetch("SSO_SCOPE_CLAIM", "scope").to_s.strip.presence || "scope"

  def self.missing_vars
    %w[SUPABASE_JWKS_URL SUPABASE_JWT_ISS SUPABASE_JWT_AUD].select { |k| ENV[k].to_s.strip.empty? }
  end

  # Kontrak JWT belum lengkap -> adapter fail-closed (503 jujur). DILARANG bypass.
  def self.configured? = missing_vars.empty?

  def self.session_configured? = session_secret.present? && session_secret.length >= 32
end
