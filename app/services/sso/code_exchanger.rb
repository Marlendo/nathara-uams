require "json"
require "net/http"
require "uri"

module Sso
  # Penukar sso-code di BFF (SA-0004 §5.2 / B-EX-1).
  #
  # Server yang memegang code_verifier dan anon key — browser TIDAK pernah
  # menerima refresh token, dan service_role DILARANG total. Permintaan:
  #   POST <SSO_TOKEN_URL>  (= edge resmi .../functions/v1/sso-token)
  #   apikey: <SUPABASE_ANON_KEY>          (publishable, via file VPS 600)
  #   { grant_type: "authorization_code", client_id: "uams",
  #     redirect_uri: "https://uams.nathara.ac.id/auth/callback" (SAMA-PERSIS
  #     dengan initiate), code: <sekali-pakai>, code_verifier: <verifier> }
  #
  # Jalur GoTrue lama (?grant_type=pkce + {auth_code}) DIHAPUS: gerbang itu
  # bukan guard SSO dan menjawab 404 flow_state_not_found. code sekali-pakai —
  # DILARANG retry/double-exchange; gagal = user mengulang initiate baru 1x.
  # Log/audit HANYA boolean dan kode HTTP. code/verifier/access_token TIDAK
  # pernah ditulis ke log (B-SIMRS-c).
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
      raise ExchangeFailed, "kode SSO kosong" if code.to_s.strip.empty?
      raise ExchangeFailed, "code_verifier kosong" if verifier.to_s.strip.empty?

      uri = exchange_uri!
      response = post(uri, code: code, verifier: verifier)
      unless response.is_a?(Net::HTTPSuccess)
        # Status saja — TIDAK ada body/code/verifier di log.
        raise ExchangeFailed.new("SSO menolak tukar-code (HTTP #{response.code})", status: response.code.to_i)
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

    def self.exchange_uri!
      url = SsoConfig.token_url
      raise NotConfigured, "URL tukar-code SSO belum dikonfigurasi" if url.nil?
      raise NotConfigured, "SUPABASE_ANON_KEY belum dikonfigurasi" if SsoConfig.anon_key.nil?

      uri = URI.parse(url)
      raise NotConfigured, "URL tukar-code SSO tidak valid" unless uri.is_a?(URI::HTTP) && uri.host.present?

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
        request.body = {
          grant_type: "authorization_code",
          client_id: SsoConfig::CLIENT_ID,
          redirect_uri: SsoConfig::REDIRECT_URI,
          code: code,
          code_verifier: verifier
        }.to_json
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
