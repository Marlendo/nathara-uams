require "net/http"
require "uri"

module Sso
  # Verifikasi JWT handoff RS256 prod via JWKS resmi (env-driven, fail-closed).
  #
  # - Hanya cache KUNCI (TTL default 10 menit, tunable SSO_JWKS_TTL_MS).
  #   DILARANG cache decision user: tiap request verifikasi signature+expiry sendiri.
  # - Cek iss + aud wajib cocok (exact) + expiry dengan skew ±CLOCK_SKEW_S.
  class TokenVerifier
    CACHE_KEY = "sso:jwks_keys_v1".freeze

    class NotConfigured < StandardError; end
    class InvalidToken < StandardError; end

    def self.verify!(token)
      raise NotConfigured, "SSO belum dikonfigurasi (#{SsoConfig.missing_vars.join(', ')} kosong)" unless SsoConfig.configured?
      raise InvalidToken, "token kosong" if token.to_s.strip.empty?

      keys = jwks_keys
      _payload, header = JWT.decode(token, nil, false)
      kid = header["kid"].to_s
      jwk_data = keys[kid]
      raise InvalidToken, "kunci #{kid.present? ? kid : '(tanpa kid)'} tidak dikenal" if jwk_data.nil?

      payload, = JWT.decode(
        token,
        JWT::JWK.import(jwk_data).public_key,
        true,
        {
          algorithm: "RS256",
          iss: SsoConfig.jwt_iss, verify_iss: true,
          aud: SsoConfig.jwt_aud, verify_aud: true,
          verify_expiration: true,
          leeway: SsoConfig.clock_skew_s
        }
      )
      payload
    rescue JWT::ExpiredSignature
      raise InvalidToken, "token kedaluwarsa"
    rescue JWT::InvalidIssuerError
      raise InvalidToken, "iss tidak cocok"
    rescue JWT::InvalidAudError
      raise InvalidToken, "aud tidak cocok"
    rescue JWT::DecodeError => e
      raise InvalidToken, "token tidak valid (#{e.class})"
    end

    # kid -> JWK hash, di-cache TTL SsoConfig.jwks_ttl_s. QA assert: fetch JWKS <=1x/10 mnt steady-state.
    def self.jwks_keys
      Rails.cache.fetch(CACHE_KEY, expires_in: SsoConfig.jwks_ttl_s) do
        jwks = fetch_jwks!
        Array(jwks["keys"]).each_with_object({}) { |k, h| h[k["kid"].to_s] = k }
      end
    end

    def self.fetch_jwks!
      uri = URI.parse(SsoConfig.jwks_url)
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                       open_timeout: 5, read_timeout: 5) do |http|
        http.get(uri.request_uri, "Accept" => "application/json")
      end
      raise InvalidToken, "JWKS menjawab #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    rescue JSON::ParserError
      raise InvalidToken, "JWKS bukan JSON"
    rescue SocketError, Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED => e
      raise InvalidToken, "JWKS tidak terjangkau (#{e.class})"
    end
    private_class_method :fetch_jwks!
  end
end
