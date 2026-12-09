module Sso
  # Sesi aplikasi sendiri (cookie signed, BUKAN JWT prod).
  #
  # - Cookie: SsoConfig::SESSION_COOKIE ("uams-sso"), signed HMAC dengan
  #   UAMS_APP_SECRET (>=32 char via file VPS). Tanpa secret = fail-closed.
  # - Isi: {uid, sub, role, scope, scopes, client, iat, hard_exp, exp, rck}.
  #   `iat`/`hard_exp` = titik awal dan batas absolut 24 jam; TIDAK berubah
  #   saat sliding. `exp` = sliding 12 jam, dipotong ke hard_exp.
  # - Client binding (sub -> client_id) disimpan di cookie signed dan dicek
  #   tiap request/re-check; sub lintas-client ditolak.
  # - Logout = hapus cookie sesi app (+ redirect logout IdP di controller).
  class Session
    class NotConfigured < StandardError; end

    def self.verifier
      secret = SsoConfig.session_secret
      raise NotConfigured, "UAMS_APP_SECRET kosong/pendek" unless secret.present? && secret.length >= 32

      ActiveSupport::MessageVerifier.new(secret, digest: "SHA256", serializer: JSON)
    end

    # issued_at = waktu issue AWAL (detik/Time). Diteruskan saat sliding supaya
    # iat tidak ditimpa dan hard_exp tidak bergeser (U-2).
    def self.issue(cookies, user, scope: SsoConfig::APP_SCOPE, scopes: nil, client: SsoConfig::CLIENT_ID, issued_at: nil)
      now = Time.current
      started = issued_at.nil? ? 0 : issued_at.to_i
      started = now.to_i unless started.positive?
      hard_exp = started + SsoConfig::SESSION_MAX
      data = build_data(user: user, scope: scope, scopes: scopes, client: client,
                        timing: { now: now, started: started, hard_exp: hard_exp })
      cookies[SsoConfig::SESSION_COOKIE] = {
        value: verifier.generate(data),
        httponly: true,
        secure: Rails.env.production?,
        same_site: :lax,
        path: "/"
      }
      data
    end

    def self.build_data(user:, scope:, scopes:, client:, timing:)
      now = timing[:now]
      started = timing[:started]
      hard_exp = timing[:hard_exp]
      {
        "uid" => user.id,
        "sub" => user.supabase_sub,
        "role" => user.role,
        "scope" => scope,
        "scopes" => scopes.is_a?(Array) ? scopes : [],
        "client" => client,
        "iat" => started,
        "hard_exp" => hard_exp,
        "exp" => [now.to_i + SsoConfig::SESSION_TTL, hard_exp].min,
        "rck" => (now + SsoConfig.role_recheck_minutes.minutes).to_i
      }
    end

    # {data:, recheck:} atau nil bila cookie tak valid/kedaluwarsa.
    def self.read(cookies)
      raw = cookies[SsoConfig::SESSION_COOKIE].to_s
      return nil if raw.empty?

      data = verifier.verify(raw)
      return nil unless data.is_a?(Hash) && data["uid"].present?

      now = Time.current.to_i
      return nil if data["exp"].to_i <= now

      # Batas absolut: cookie lama (tanpa hard_exp) memakai iat + SESSION_MAX.
      hard_exp = data["hard_exp"].to_i
      hard_exp = data["iat"].to_i + SsoConfig::SESSION_MAX unless hard_exp.positive?
      return nil if now > hard_exp
      return nil if data["iat"].to_i <= 0 || (now - data["iat"].to_i) > SsoConfig::SESSION_MAX

      { data: data, recheck: data["rck"].to_i <= now }
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      nil
    end

    def self.clear(cookies)
      cookies.delete(SsoConfig::SESSION_COOKIE, path: "/")
    end
    private_class_method :build_data
  end
end
