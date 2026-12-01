module Api
  module V1
    module Sso
      # Satu-satunya jalan masuk user: SSO pusat Nathara (Model B final).
      #
      # - GET  /api/v1/sso/login   -> 302 murni ke https://sso.nathara.ac.id/ (+ safeNext /app/*)
      # - POST /api/v1/sso/session -> validasi JWT handoff (JWKS prod) -> provision -> cookie sesi app
      # - GET  /api/v1/sso/me      -> sesi saat ini (401 bila tanpa/tak valid sesi)
      # - DELETE /api/v1/sso/logout -> hapus sesi app (+ URL logout IdP untuk FE)
      #
      # TANPA PKCE per-app, TANPA /api/auth/callback interim, TANPA redirect_to
      # callback app. Kontrak JWT env-driven; kosong = fail-closed 503.
      class SessionsController < ActionController::API
        # API-only tanpa helper cookies bawaan; sesi app "uams-sso" butuh cookies.
        include ActionController::Cookies

        # GET /api/v1/sso/login?next=/app/...
        def login
          target = SsoConfig.login_base_url + "/login"
          query = { next: safe_next }.compact
          redirect_to(query.any? ? "#{target}?#{query.to_query}" : target, allow_other_host: true)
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

        # safeNext: path relatif internal allowlist prefix /app/* saja.
        # Tolak //, http, backslash (anti open-redirect).
        def safe_next
          nxt = params[:next].to_s.strip
          return nil if nxt.empty?
          return nil unless nxt.start_with?("/app")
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
