require "base64"
require "erb"
require "openssl"
require "securerandom"

module Api
  module V1
    module Sso
      # Satu-satunya jalan masuk user: SSO pusat Nathara (PKCE berkonteks S256).
      #
      # - GET  /api/v1/sso/login   -> 302 BERKONTEKS ke /login IdP: client_id,
      #     redirect_uri, scope, state, code_challenge S256 + cookie flow sekali-pakai
      # - POST /api/v1/sso/session -> (modul-1) masih terima {token}; modul-2 mengganti
      #     menjadi penukar-code BFF {code,state} + KILL Bearer
      # - GET  /api/v1/sso/me      -> sesi saat ini (401 bila tanpa/tak valid sesi)
      # - DELETE /api/v1/sso/logout -> hapus sesi app (+ URL logout IdP untuk FE)
      #
      # Validasi JWT = iss exact + role/scope exact + exp/skew, TANPA aud.
      # Kontrak env-driven; kosong = fail-closed 503.
      class SessionsController < ActionController::API
        # API-only tanpa helper cookies bawaan; sesi app "uams-sso" butuh cookies.
        include ActionController::Cookies

        # GET /api/v1/sso/login?next=/app/...
        # Initiate 302 BERKONTEKS (SA-0002 Bukti-a). PKCE via stdlib, NOL dep baru.
        def login
          return render_error("SSO belum dikonfigurasi", :service_unavailable, code: "SSO_NOT_CONFIGURED") unless SsoConfig.configured?
          unless SsoConfig.session_configured?
            return render_error("Sesi aplikasi belum dikonfigurasi", :service_unavailable, code: "SSO_SESSION_NOT_CONFIGURED")
          end

          # state 32 byte + verifier 64 byte (b64url tanpa padding), challenge = S256.
          state = SecureRandom.urlsafe_base64(32, padding: false)
          verifier = SecureRandom.urlsafe_base64(64, padding: false)
          challenge = Base64.urlsafe_encode64(OpenSSL::Digest::SHA256.digest(verifier), padding: false)
          next_path = safe_next

          ::Sso::Flow.issue(cookies, state: state, verifier: verifier, next_path: next_path)

          query = {
            "response_type" => "code",
            "client_id" => SsoConfig::CLIENT_ID,
            "redirect_uri" => SsoConfig::REDIRECT_URI,
            "scope" => SsoConfig::AUTHORIZE_SCOPE,
            "state" => state,
            "code_challenge" => challenge,
            "code_challenge_method" => "S256"
          }.map { |key, value| "#{ERB::Util.url_encode(key)}=#{ERB::Util.url_encode(value)}" }.join("&")

          # Audit tanpa nilai sensitif: TIDAK pernah log state/verifier/challenge.
          Rails.logger.info(
            "[SSO] initiate client_id=#{SsoConfig::CLIENT_ID} " \
            "state_present=#{state.present?} challenge_present=#{challenge.present?} " \
            "next_safe=#{next_path.present?}"
          )
          redirect_to("#{SsoConfig.login_base_url}/login?#{query}", allow_other_host: true)
        rescue ::Sso::Flow::NotConfigured => e
          render_error(e.message, :service_unavailable, code: "SSO_SESSION_NOT_CONFIGURED")
        end

        # POST /api/v1/sso/session { token: "<jwt handoff>" }
        # (juga menerima Authorization: Bearer <jwt>)
        def create
          unless SsoConfig.configured?
            return render_error("SSO belum dikonfigurasi", :service_unavailable, code: "SSO_NOT_CONFIGURED")
          end
          unless SsoConfig.session_configured?
            return render_error("Sesi aplikasi belum dikonfigurasi", :service_unavailable, code: "SSO_SESSION_NOT_CONFIGURED")
          end

          token = params[:token].to_s.presence || bearer_token
          begin
            payload = ::Sso::TokenVerifier.verify!(token)
          rescue ::Sso::TokenVerifier::NotConfigured => e
            return render_error(e.message, :service_unavailable, code: "SSO_NOT_CONFIGURED")
          rescue ::Sso::TokenVerifier::InvalidToken => e
            Rails.logger.warn("[SSO] handoff ditolak: #{e.message}")
            return render_error("Login SSO tidak valid", :unauthorized, code: "SSO_INVALID_TOKEN")
          end

          begin
            result = ::Sso::Provisioner.call!(payload)
          rescue ::Sso::Provisioner::Denied => e
            return render_error("Akun SSO tidak memiliki akses UAMS. Hubungi admin.", :forbidden, code: "SSO_ACCESS_DENIED")
          rescue ::Sso::Provisioner::Misconfigured => e
            return render_error(e.message, :service_unavailable, code: "SSO_MISCONFIGURED")
          rescue ActiveRecord::RecordInvalid => e
            Rails.logger.warn("[SSO] provision gagal: #{e.record.errors.full_messages.join(', ')}")
            return render_error("Provision akun gagal", :unprocessable_entity, code: "SSO_PROVISION_FAILED")
          end

          ::Sso::Session.issue(cookies, result.user)
          render json: {
            success: true,
            data: { id: result.user.id, email: result.user.email, role: result.user.role,
                    linked: result.linked, created: result.created }
          }, status: :ok
        end

        # GET /api/v1/sso/me
        def me
          session = current_sso_session
          return render_error("Belum login. Masuk via SSO Nathara.", :unauthorized, code: "SSO_UNAUTHORIZED") if session.nil?

          user = session_user(session)
          return render_error("Akun tidak aktif", :forbidden, code: "SSO_ACCOUNT_INACTIVE") if user.nil?

          render json: {
            success: true,
            data: { id: user.id, email: user.email, role: user.role,
                    first_name: user.first_name, last_name: user.last_name }
          }, status: :ok
        end

        # DELETE /api/v1/sso/logout
        def destroy
          ::Sso::Session.clear(cookies) if SsoConfig.session_configured?
          render json: {
            success: true,
            data: { logout_url: "#{SsoConfig.login_base_url}/logout" }
          }, status: :ok
        end

        private

        # safeNext tegas (D-PKCE-3, sinkron dengan FE): HANYA "/app" exact atau
        # prefix "/app/". Tolak /application, /appx, //, http, backslash, scheme.
        def safe_next
          nxt = params[:next].to_s.strip
          return nil if nxt.empty?
          return nil unless nxt == "/app" || nxt.start_with?("/app/")
          return nil if nxt.start_with?("//") || nxt.include?("\\") || nxt.match?(%r{\A/[a-z]+:}i) || nxt.include?("://")

          uri = URI.parse(nxt) rescue nil
          return nil if uri.nil? || uri.host.present? || uri.scheme.present?

          nxt
        end

        def bearer_token
          request.headers["Authorization"].to_s.sub(/\ABearer /i, "").presence
        end

        def current_sso_session
          return nil unless SsoConfig.session_configured?

          ::Sso::Session.read(cookies)
        rescue ::Sso::Session::NotConfigured
          nil
        end

        def session_user(session)
          user = User.find_by(id: session[:data]["uid"])
          return nil if user.nil? || !user.active?

          user
        end

        def render_error(message, status, code: "ERROR")
          render json: { success: false, error: { code: code, message: message } }, status: status
        end
      end
    end
  end
end
