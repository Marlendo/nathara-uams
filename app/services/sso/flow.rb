module Sso
  # Flow cookie PKCE sekali-pakai (D-PKCE-1 / SA-0002 §5.1).
  #
  # - Cookie "uams-sso-flow" berisi state + code_verifier + next yang DITANDATANGANI
  #   HMAC-SHA256 memakai UAMS_APP_SECRET yang sama dengan sesi (file VPS 600).
  # - httpOnly + Secure (prod) + SameSite=Lax + Max-Age 600 detik (10 menit).
  # - TIDAK menyimpan secret IdP / service_role; state & verifier dibuang setelah
  #   tukar-code (modul-2) lewat `consume`. NILAI state/verifier DILARANG di log.
  class Flow
    class NotConfigured < StandardError; end

    def self.issue(cookies, state:, verifier:, next_path: nil)
      data = {
        "state" => state,
        "verifier" => verifier,
        "next" => next_path,
        "iat" => Time.current.to_i
      }
      cookies[SsoConfig::FLOW_COOKIE] = {
        value: signer.generate(data),
        httponly: true,
        secure: Rails.env.production?,
        same_site: :lax,
        path: "/",
        max_age: SsoConfig::FLOW_TTL
      }
      data
    end

    # Baca flow cookie. Nilai mentah TIDAK pernah dicatat ke log.
    def self.read(cookies)
      raw = cookies[SsoConfig::FLOW_COOKIE].to_s
      return nil if raw.empty?

      data = signer.verify(raw)
      return nil unless data.is_a?(Hash) && data["state"].present? && data["verifier"].present?

      issued = data["iat"].to_i
      return nil if issued <= 0 || (Time.current.to_i - issued) > SsoConfig::FLOW_TTL

      data
    rescue ActiveSupport::MessageVerifier::InvalidSignature
      nil
    end

    # Sekali-pakai: baca lalu hapus cookie. Dipanggil BFF penukar-code (modul-2).
    def self.consume(cookies)
      data = read(cookies)
      clear(cookies)
      data
    end

    def self.clear(cookies)
      cookies.delete(SsoConfig::FLOW_COOKIE, path: "/")
    end

    def self.signer
      secret = SsoConfig.session_secret
      raise NotConfigured, "UAMS_APP_SECRET kosong/pendek" unless secret.present? && secret.length >= 32

      ActiveSupport::MessageVerifier.new(secret, digest: "SHA256", serializer: JSON)
    end
    private_class_method :signer
  end
end
