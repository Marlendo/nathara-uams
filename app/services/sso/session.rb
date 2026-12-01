module Sso
  # Sesi aplikasi sendiri (cookie signed, BUKAN JWT prod).
  #
  # - Cookie: SsoConfig::SESSION_COOKIE ("uams-sso"), signed HMAC dengan
  #   UAMS_APP_SECRET (>=32 char via file VPS). Tanpa secret = fail-closed.
  # - Isi: {uid, sub, role, scope, iat, exp, rck} — re-validasi mapping ke DB
  #   tiap SSO_ROLE_RECHECK_MINUTES (single source = tabel users lokal).
  # - Logout = hapus cookie sesi app (+ redirect logout IdP di controller).
  class Session
    class NotConfigured < StandardError; end

    def self.verifier
      secret = SsoConfig.session_secret
      raise NotConfigured, "UAMS_APP_SECRET kosong/pendek" unless secret.present? && secret.length >= 32

      ActiveSupport::MessageVerifier.new(secret, digest: "SHA256", serializer: JSON)
    end

    def self.issue(cookies, user, scope: SsoConfig::APP_SCOPE)
      now = Time.current
      data = {
        "uid" => user.id,
        "sub" => user.supabase_sub,
        "role" => user.role,
        "scope" => scope,
        "iat" => now.to_i,
        "exp" => (now + SsoConfig::SESSION_TTL).to_i,
        "rck" => (now + SsoConfig.role_recheck_minutes.minutes).to_i
      }
      cookies[SsoConfig::SESSION_COOKIE] = {
        value: verifier.generate(data),
        httponly: true,
        secure: Rails.env.production?,
        same_site: :lax,
        path: "/"
      }
      data
    end

    # {data:, recheck:} atau nil bila cookie tak valid/kedaluwarsa.
    def self.read(cookies)
      raw = cookies[SsoConfig::SESSION_COOKIE].to_s
      return nil if raw.empty?

      data = verifier.verify(raw)
      return nil unless data.is_a?(Hash) && data["uid"].present?

      now = Time.current.to_i
      return nil if data["exp"].to_i <= now
      return nil if data["iat"].to_i <= 0 || (now - data["iat"].to_i) > SsoConfig::SESSION_MAX

      { data: data, recheck: data["rck"].to_i <= now }
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      nil
    end

    def self.clear(cookies)
      cookies.delete(SsoConfig::SESSION_COOKIE, path: "/")
    end
  end
end
