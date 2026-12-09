# SSO pusat Nathara — satu-satunya jalan masuk user (PKCE berkonteks S256).
#
# /login app = SATU tombol -> initiate 302 berkonteks ke IdP
# (client_id + redirect_uri + state + code_challenge S256, TANPA scope —
# AUTHORIZE_SCOPE dikosongkan), cookie flow "uams-sso-flow" httpOnly 10 mnt
# sekali-pakai (3x Max-Age=600). Callback /auth/callback menukar ?code&state di
# BFF via EDGE RESMI .../functions/v1/sso-token (DILARANG GoTrue), validasi JWT
# RS256 via JWKS resmi, lalu sesi app + claimState 60 dtk.
#
# SEMUA nilai env-driven (SOP §7). Kontrak JWT (iss + role + scopes exact + exp) =
# SSOT PM Production (§5 TODO-SSO-2 FINAL). AUD TIDAK dijadikan syarat/gate:
# hanya pembanding client binding (D-1 TANPA-AUD tetap berlaku). Kosong =
# fail-closed (503 jujur), DILARANG mengarang di kode.
module SsoConfig
  # Guard kanonis (exact-match, case-sensitive, default-deny):
  #   role == 'admin' AND Array.isArray(scopes) AND scopes.include?('UAMS')
  #   AND client binding == CLIENT_ID  (sub lintas-client DITOLAK)
  # scopes = klaim JWT PLURAL bertipe JSON array of strings. TIDAK ADA fallback
  # "absen -> UAMS": scope absen/bukan array = DENY.
  APP_SCOPE = "UAMS".freeze
  ALLOWED_ROLES = %w[admin].freeze

  # Klaim peran yang dipetakan ke kolom users.role (whitelist; tak dikenal -> requester + audit).
  KNOWN_ROLES = %w[admin manager technician requester].freeze

  # Cookie sesi aplikasi (signed, httpOnly, Secure + SameSite=Lax).
  SESSION_COOKIE = "uams-sso".freeze

  # OAuth client UAMS di SSO pusat — nilai FINAL human (PM-0002 §8).
  # registrasi client + redirect_uri = allowlist oleh human; DEV DILARANG
  # cek/ubah env prod. PKCE S256 via stdlib (OpenSSL/SecureRandom), NOL dep baru.
  CLIENT_ID = "uams".freeze
  REDIRECT_URI = "https://uams.nathara.ac.id/auth/callback".freeze
  POST_LOGOUT_URI = "https://uams.nathara.ac.id/".freeze
  # Scope authorize DIKOSONGKAN (B-SC-1): parameter `scope` dihilangkan bila kosong
  # — JANGAN kirim `scope=` kosong. Guard membaca klaim JWT, bukan param authorize.
  AUTHORIZE_SCOPE = "".freeze
  FLOW_COOKIE = "uams-sso-flow".freeze
  FLOW_TTL = 600 # detik, cookie flow sekali-pakai (di-set ulang 3x)
  CLAIM_COOKIE = "uams-sso-claim".freeze # claimState B-SIMRS-a, signed httpOnly 60 dtk
  CLAIM_TTL = begin
    Integer(ENV.fetch("SSO_CLAIM_TTL_S", "60"))
  rescue ArgumentError, TypeError
    60
  end.clamp(1, 300)

  # Umur sesi aplikasi: 12 jam, sliding maksimal 24 jam (tunable via env).
  SESSION_TTL = (ENV.fetch("SSO_SESSION_TTL_S", "43200").to_i rescue 43200)
  SESSION_MAX = (ENV.fetch("SSO_SESSION_MAX_S", "86400").to_i rescue 86400)

  def self.jwks_url = ENV["SUPABASE_JWKS_URL"].to_s.strip.presence
  def self.jwt_iss = ENV["SUPABASE_JWT_ISS"].to_s.strip.presence
  # URL tukar-code = EDGE RESMI `POST https://api.nathara.ac.id/functions/v1/sso-token`
  # (nama env KEEP SSO_TOKEN_URL, nilai via file VPS 600). GoTrue `auth/v1/token`
  # / `?grant_type=pkce` DILARANG total. Kosong = fail-closed 503.
  def self.token_url = ENV["SSO_TOKEN_URL"].to_s.strip.presence
  # anon/publishable key prod via file VPS 600 (kustodi DevOps). service_role DILARANG.
  def self.anon_key = ENV["SUPABASE_ANON_KEY"].to_s.strip.presence
  def self.login_base_url = ENV.fetch("SSO_LOGIN_URL", "https://sso.nathara.ac.id").to_s.strip.chomp("/").presence || "https://sso.nathara.ac.id"
  def self.session_secret = ENV["UAMS_APP_SECRET"].to_s.presence
  def self.jwks_ttl_s = (ENV.fetch("SSO_JWKS_TTL_MS", "600000").to_i / 1000.0).ceil.clamp(60, 3600)
  def self.clock_skew_s = ENV.fetch("CLOCK_SKEW_S", "60").to_i.clamp(0, 600)
  def self.role_recheck_minutes = ENV.fetch("SSO_ROLE_RECHECK_MINUTES", "10").to_i.clamp(1, 120)

  # Nama klaim peran/scope di JWT prod (SSOT PM Production §5 TODO-SSO-2 FINAL).
  # Kunci FINAL = "scopes" (PLURAL, top-level, array of strings); kunci "scope"
  # (singular) TIDAK PERNAH ada di JWT. Mendukung path bertitik bila PM ubah.
  def self.role_claim = ENV.fetch("SSO_ROLE_CLAIM", "role").to_s.strip.presence || "role"
  def self.scope_claim = ENV.fetch("SSO_SCOPE_CLAIM", "scopes").to_s.strip.presence || "scopes"

  def self.missing_vars
    %w[SUPABASE_JWKS_URL SUPABASE_JWT_ISS].select { |k| ENV[k].to_s.strip.empty? }
  end

  # Kontrak JWT belum lengkap (AUD tidak dihitung) -> fail-closed (503 jujur). DILARANG bypass.
  def self.configured? = missing_vars.empty?

  def self.session_configured? = session_secret.present? && session_secret.length >= 32
end
