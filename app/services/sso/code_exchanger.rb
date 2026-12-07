require "json"
require "net/http"
require "uri"

module Sso
  # Penukar sso-code di BFF (SA-0002 §5.2 / D-PKCE-2).
  #
  # Server yang memegang code_verifier dan anon key — browser TIDAK pernah
  # menerima refresh token, dan service_role DILARANG total. Permintaan:
  #   POST <SSO_TOKEN_URL>?grant_type=pkce
  #   apikey: <SUPABASE_ANON_KEY>
  #   { auth_code: <code>, code_verifier: <verifier> }
  #
  # Log/audit HANYA boolean dan kode HTTP. code/verifier/access_token TIDAK
  # pernah ditulis ke log (Gap-7 SA-0002).
  class CodeExchanger
    class NotConfigured < StandardError; end

    class ExchangeFailed < StandardError
      attr_reader :status

      def initialize(message, status: nil)
        @status = status
        super(message)
      end
    end

    def self.call!(code:, verifier:)
      uri = exchange_uri!(code, verifier)
      response = post(uri, code: code, verifier: verifier)
      unless response.is_a?(Net::HTTPSuccess)
        # Status saja — TIDAK ada body/code/verifier di log.
        raise ExchangeFailed, "SSO menolak tukar-code (HTTP #{response.code})", status: response.code.to_i
      end

      payload = parse(response.body)
      token = payload["access_token"].to_s.strip.presence
      raise ExchangeFailed, "access_token absen dari respons tukar-code" if token.nil?

      sub = payload["sub"].to_s.strip.presence ||
            payload.dig("user", "id").to_s.strip.presence ||
            payload.dig("user", "sub").to_s.strip.presence

      { access_token: token, sub: sub }
    rescue JSON::ParserError
      raise ExchangeFailed, "respons tukar-code bukan JSON"
    rescue SocketError, Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED => e
      raise ExchangeFailed, "tukar-code tidak terjangkau (#{e.class})"
    end

    def self.exchange_uri!(code, verifier)
      url = SsoConfig.token_url
      raise NotConfigured, "URL tukar-code SSO belum dikonfigurasi" if url.nil?
      raise NotConfigured, "SUPABASE_ANON_KEY belum dikonfigurasi" if SsoConfig.anon_key.nil?
      raise ExchangeFailed, "kode SSO kosong" if code.to_s.strip.empty?
      raise ExchangeFailed, "code_verifier kosong" if verifier.to_s.strip.empty?

      uri = URI.parse(url)
      raise NotConfigured, "URL tukar-code SSO tidak valid" unless uri.is_a?(URI::HTTP) && uri.host.present?

      uri.query = [uri.query, "grant_type=pkce"].compact.reject(&:empty?).join("&")
      uri
    end
    private_class_method :exchange_uri!

    def self.post(uri, code:, verifier:)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                           open_timeout: 5, read_timeout: 5) do |http|
        request = Net::HTTP::Post.new(uri.request_uri)
        request["Content-Type"] = "application/json"
        request["Accept"] = "application/json"
        request["apikey"] = SsoConfig.anon_key
        request.body = { auth_code: code, code_verifier: verifier }.to_json
        http.request(request)
      end
    end
    private_class_method :post

    def self.parse(body)
      JSON.parse(body).tap { |value| raise JSON::ParserError, "bukan objek" unless value.is_a?(Hash) }
    end
    private_class_method :parse
  end
end
