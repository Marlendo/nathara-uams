require "net/http"
require "uri"

module Sso
  # Verifikasi JWT akses hasil penukaran code RS256 via JWKS resmi (env-driven, fail-closed).
  #
  # - Hanya cache KUNCI (TTL default 10 menit, tunable SSO_JWKS_TTL_MS).
  #   DILARANG cache decision user: tiap request verifikasi signature+expiry sendiri.
  # - Validasi = iss exact + expiry dengan skew ±CLOCK_SKEW_S. AUD TIDAK dibaca,
  #   TIDAK dicek, TIDAK dijadikan syarat (keputusan human FINAL).
  class TokenVerifier
    CACHE_KEY = "sso:jwks_keys_v1".freeze

    class NotConfigured < StandardError; end

    # reason dipakai controller untuk log `sso-auth-reject reason=...` tanpa
    # menyertakan nilai token/kid/email (B-SIMRS-c).
    class InvalidToken < StandardError
      attr_reader :reason

      def initialize(message, reason: nil)
        @reason = reason
        super(message)
      end
    end

    def self.verify!(token)
      raise NotConfigured, "SSO belum dikonfigurasi (#{SsoConfig.missing_vars.join(', ')} kosong)" unless SsoConfig.configured?
      raise InvalidToken.new("token kosong", reason: "token-missing") if token.to_s.strip.empty?

      keys = jwks_keys
      _payload, header = JWT.decode(token, nil, false)
      kid = header["kid"].to_s
      jwk_data = keys[kid]
      raise InvalidToken.new("kunci tidak dikenal", reason: "kid") if jwk_data.nil?

      payload, = JWT.decode(
        token,
        JWT::JWK.import(jwk_data).public_key,
        true,
        {
          algorithm: "RS256",
          iss: SsoConfig.jwt_iss, verify_iss: true,
          verify_expiration: true,
          leeway: SsoConfig.clock_skew_s
        }
      )
      payload
    rescue JWT::ExpiredSignature
      raise InvalidToken.new("token kedaluwarsa", reason: "expired")
    rescue JWT::InvalidIssuerError
      raise InvalidToken.new("iss tidak cocok", reason: "issuer")
    rescue JWT::DecodeError => e
      raise InvalidToken.new("token tidak valid", reason: "token-#{e.class.name.demodulize.underscore}")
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
      raise InvalidToken.new("JWKS menjawab", reason: "jwks-fetch-fail") unless response.is_a?(Net::HTTPSuccess)

      JSON.parse(response.body)
    rescue JSON::ParserError
      raise InvalidToken.new("JWKS bukan JSON", reason: "jwks-fetch-fail")
    rescue SocketError, Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED
      raise InvalidToken.new("JWKS tidak terjangkau", reason: "jwks-fetch-fail")
    end
    private_class_method :fetch_jwks!
  end
end
