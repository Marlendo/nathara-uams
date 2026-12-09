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
      #     redirect_uri, state, code_challenge S256 (TANPA scope) + cookie flow
      #     sekali-pakai (3x Max-Age=600)
      # - POST /api/v1/sso/session -> penukar-code BFF {code,state}: state cookie
      #     di-consume, tukar via EDGE sso-token (anon key server-side), JWT JWKS,
      #     guard, sesi app + claimState 60 dtk
      # - GET  /api/v1/sso/me      -> sesi saat ini (401 bila tanpa/tak valid sesi/klaim)
      # - DELETE /api/v1/sso/logout -> hapus sesi/klaim/flow (+ URL logout IdP untuk FE)
      #
      # Validasi JWT = iss exact + role/scopes exact (array) + exp/skew + client
      # binding; aud HANYA pembanding (D-1 TANPA-AUD tetap berlaku).
      # Kontrak env-driven; kosong = fail-closed 503.
      class SessionsController < ActionController::API # rubocop:disable Metrics/ClassLength -- alur SSO (initiate + BFF + guard) sengaja satu pintu
        # API-only tanpa helper cookies bawaan; sesi app "uams-sso" butuh cookies.
        include ActionController::Cookies

        # GET /api/v1/sso/login?next=/app/...
        # Initiate 302 BERKONTEKS (SA-0002 Bukti-a). PKCE via stdlib, NOL dep baru.
        def login # rubocop:disable Metrics/MethodLength -- initiate PKCE: konteks + cookie + audit satu alur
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
          }.reject { |_key, value| value.nil? || value.to_s.empty? } # B-SC-1: JANGAN kirim scope= kosong
            .map { |key, value| "#{ERB::Util.url_encode(key)}=#{ERB::Util.url_encode(value)}" }.join("&")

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

        # POST /api/v1/sso/session { code, state } — penukar-code BFF.
        # Jalur token-langsung lama DIHAPUS total (D-PKCE-2).
        def create
          return unless exchange_ready?

          code = params[:code].to_s.strip
          state = params[:state].to_s.strip
          return render_error("Kode SSO absen", :bad_request, code: "SSO_CODE_MISSING") if code.empty?
          return render_error("State SSO absen", :bad_request, code: "SSO_STATE_MISSING") if state.empty?

          flow = validate_flow!(state, code) # read + hapus cookie (sekali-pakai)
          return if flow.nil?

          exchanged = exchange_code!(code, flow["verifier"].to_s)
          return if exchanged.nil?

          ::Sso::Flow.reissue(cookies, flow) # cookie flow ke-2 / 3 (B-CK-1)
          payload = verify_access_token!(exchanged[:access_token])
          return if payload.nil?
          return if sub_mismatch?(exchanged[:sub], payload["sub"])
          result = provision_sso!(payload)
          return if result.nil?

          issue_session!(result, flow)
        end

        # GET /api/v1/sso/me
        def me
          session = current_sso_session
          return render_error("Belum login. Masuk via SSO Nathara.", :unauthorized, code: "SSO_UNAUTHORIZED") if session.nil?

          user = session_user(session)
          return render_error("Akun tidak aktif", :forbidden, code: "SSO_ACCOUNT_INACTIVE") if user.nil?

          # claimState 60 dtk (B-SIMRS-a): klaim yang ADA wajib valid & sub cocok.
          unless ::Sso::Claim.accepts?(cookies, sub: session[:data]["sub"].to_s)
            ::Sso::Claim.clear(cookies)
            Rails.logger.warn(reject_log("state claim_present=true claim_valid=false"))
            return render_error("Klaim SSO tidak valid", :unauthorized, code: "SSO_STATE")
          end

          render json: {
            success: true,
            data: { id: user.id, email: user.email, role: user.role,
                    first_name: user.first_name, last_name: user.last_name }
          }, status: :ok
        end

        # DELETE /api/v1/sso/logout
        def destroy
          if SsoConfig.session_configured?
            ::Sso::Session.clear(cookies)
            ::Sso::Claim.clear(cookies)
            ::Sso::Flow.clear(cookies)
          end
          logout_params = { client_id: SsoConfig::CLIENT_ID,
                            post_logout_redirect_uri: SsoConfig::POST_LOGOUT_URI }
          render json: {
            success: true,
            data: { logout_url: "#{SsoConfig.login_base_url}/logout?#{logout_params.to_query}" }
          }, status: :ok
        end

        private

        # safeNext tegas (D-PKCE-3, sinkron dengan FE): HANYA "/app" exact atau
        # prefix "/app/". Tolak /application, /appx, //, http, backslash, scheme.
        def safe_next(candidate = params[:next])
          nxt = candidate.to_s.strip
          return nil if nxt.empty?
          return nil unless nxt == "/app" || nxt.start_with?("/app/")
          return nil if nxt.start_with?("//") || nxt.include?("\\") || nxt.match?(%r{\A/[a-z]+:}i) || nxt.include?("://")

          uri = URI.parse(nxt) rescue nil
          return nil if uri.nil? || uri.host.present? || uri.scheme.present?

          nxt
        end

        def exchange_ready?
          unless SsoConfig.configured?
            render_error("SSO belum dikonfigurasi", :service_unavailable, code: "SSO_NOT_CONFIGURED")
            return false
          end
          unless SsoConfig.session_configured?
            render_error("Sesi aplikasi belum dikonfigurasi", :service_unavailable, code: "SSO_SESSION_NOT_CONFIGURED")
            return false
          end
          true
        end

        def issue_session!(result, flow)
          # scope/scopes/client berasal dari provisioning terverifikasi (U-1),
          # BUKAN hardcode. Label audit tetap sso-auth-reject + mask.
          session = ::Sso::Session.issue(cookies, result.user,
                                         scope: result.scope, scopes: result.scopes, client: result.client)
          ::Sso::Claim.issue(cookies, sub: session["sub"].to_s) # claimState 60 dtk (B-SIMRS-a)
          ::Sso::Flow.reissue(cookies, flow)                     # cookie flow ke-3 / 3 (B-CK-1)
          render json: {
            success: true,
            data: { id: result.user.id, email: result.user.email, role: result.user.role,
                    linked: result.linked, created: result.created,
                    next: safe_next(flow["next"]) || "/dashboard" }
          }, status: :ok
        end

        # State cookie vs state callback. Mismatch/kosong -> 401 SSO_STATE + hapus flow.
        def validate_flow!(state, code)
          flow = ::Sso::Flow.consume(cookies)
          return flow if flow && ActiveSupport::SecurityUtils.secure_compare(flow["state"].to_s, state)

          ::Sso::Flow.clear(cookies)
          Rails.logger.warn(reject_log("state state_match=false code_present=#{code.present?}"))
          render_error("State SSO tidak cocok", :unauthorized, code: "SSO_STATE")
          nil
        end

        def exchange_code!(code, verifier)
          ::Sso::CodeExchanger.call!(code: code, verifier: verifier)
        rescue ::Sso::CodeExchanger::NotConfigured => e
          render_error(e.message, :service_unavailable, code: "SSO_TOKEN_NOT_CONFIGURED")
          nil
        rescue ::Sso::CodeExchanger::ExchangeFailed => e
          # Hanya status + boolean: code/verifier/token TIDAK pernah di-log.
          Rails.logger.warn(reject_log("exchange http_status=#{e.status || 'n/a'} code_present=#{code.present?}"))
          render_error("Penukaran kode SSO gagal", :unauthorized, code: "SSO_EXCHANGE_FAILED")
          nil
        end

        def verify_access_token!(token)
          ::Sso::TokenVerifier.verify!(token)
        rescue ::Sso::TokenVerifier::NotConfigured => e
          render_error(e.message, :service_unavailable, code: "SSO_NOT_CONFIGURED")
          nil
        rescue ::Sso::TokenVerifier::InvalidToken => e
          Rails.logger.warn(reject_log("token reason=#{e.reason || 'token'}"))
          render_error("Login SSO tidak valid", :unauthorized, code: "SSO_INVALID_TOKEN")
          nil
        end

        # sub hasil exchange HARUS sama dengan sub JWT (anti mix-up).
        def sub_mismatch?(exchange_sub, jwt_sub)
          left = exchange_sub.to_s.strip
          right = jwt_sub.to_s.strip
          return false if left.present? && right.present? && ActiveSupport::SecurityUtils.secure_compare(left, right)

          reason = left.blank? || right.blank? ? "sub-missing" : "sub-mismatch"
          Rails.logger.warn(reject_log("#{reason} exchange_sub_present=#{left.present?} jwt_sub_present=#{right.present?}"))
          render_error("Identitas SSO tidak cocok", :unauthorized, code: "SSO_SUB_MISMATCH")
          true
        end

        def provision_sso!(payload)
          ::Sso::Provisioner.call!(payload)
        rescue ::Sso::Provisioner::Denied => e
          # reason STATIC dari provisioner (scope-missing/not-array/client-mismatch/…)
          # — TANPA nilai klaim/email/sub di log.
          Rails.logger.warn(reject_log("forbidden reason=#{e.reason || 'forbidden'} sub_present=#{payload['sub'].to_s.present?}"))
          render_error("Akun SSO tidak memiliki akses UAMS. Hubungi admin.", :forbidden, code: "SSO_ACCESS_DENIED")
          nil
        rescue ::Sso::Provisioner::Misconfigured => e
          render_error(e.message, :service_unavailable, code: "SSO_MISCONFIGURED")
          nil
        rescue ActiveRecord::RecordInvalid
          Rails.logger.warn(reject_log("provision-failed validation=true"))
          render_error("Provision akun gagal", :unprocessable_entity, code: "SSO_PROVISION_FAILED")
          nil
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

        # Label tunggal untuk semua penolakan auth (B-SIMRS-c): HANYA reason +
        # boolean/status. TANPA token/code/verifier/key/email/sub di log.
        def reject_log(reason)
          "sso-auth-reject reason=#{reason}"
        end

        def render_error(message, status, code: "ERROR")
          render json: { success: false, error: { code: code, message: message } }, status: status
        end
      end
    end
  end
end
