module Sso
  # claimState pasca-callback (B-SIMRS-a): cookie signed "uams-sso-claim"
  # httpOnly + Secure(prod) + SameSite=Lax, Max-Age=60 dtk, isi {sub, iat}.
  #
  # Dipakai /sso/me dan guard BE sebagai konfirmasi singkat bahwa sesi baru
  # saja dibuat dari callback (anti-replay code/state lama). Bila cookie
  # tidak ada (sesi lama / sudah kedaluwarsa) guard sesi normal tetap berlaku;
  # bila ADA, klaim wajib belum kedaluwarsa dan sub-nya harus cocok.
  # NILAI sub/iat DILARANG ditulis ke log.
  class Claim
    class NotConfigured < StandardError; end

    def self.issue(cookies, sub:, ttl: SsoConfig::CLAIM_TTL)
      raise NotConfigured, "sub SSO absen" if sub.to_s.strip.empty?

      data = { "sub" => sub, "iat" => Time.current.to_i }
      cookies[SsoConfig::CLAIM_COOKIE] = {
        value: signer.generate(data),
        httponly: true,
        secure: Rails.env.production?,
        same_site: :lax,
        path: "/",
        max_age: ttl
      }
      data
    end

    # true = tidak ada klaim (sesi lama) ATAU klaim valid (<= TTL, sub cocok).
    # false = klaim ada tetapi rusak/kedaluwarsa/sub beda -> 401 SSO_STATE.
    def self.accepts?(cookies, sub: nil, ttl: SsoConfig::CLAIM_TTL)
      raw = cookies[SsoConfig::CLAIM_COOKIE].to_s
      return true if raw.empty?

      data = signer.verify(raw)
      return false unless data.is_a?(Hash) && data["sub"].present? && data["iat"].to_i.positive?

      iat = data["iat"].to_i
      now = Time.current.to_i
      return false if iat > now + SsoConfig.clock_skew_s
      return false if (now - iat) > ttl
      sub_mismatch = sub.present? && !ActiveSupport::SecurityUtils.secure_compare(data["sub"].to_s, sub.to_s)
      return false if sub_mismatch

      true
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      false
    end

    def self.clear(cookies)
      cookies.delete(SsoConfig::CLAIM_COOKIE, path: "/")
    end

    def self.signer
      secret = SsoConfig.session_secret
      raise NotConfigured, "UAMS_APP_SECRET kosong/pendek" unless secret.present? && secret.length >= 32

      ActiveSupport::MessageVerifier.new(secret, digest: "SHA256", serializer: JSON)
    end
    private_class_method :signer
  end
end
