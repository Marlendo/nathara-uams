module Api
  module V1
    class BaseController < ApplicationController
      include Authorizable
      include WorkOrderVisibility
      include Pundit::Authorization

      before_action :authenticate_sso!
      before_action :set_current_context
      around_action :use_organization_time_zone
      around_action :use_language

      # ── Error handling ────────────────────────────────────────────────────
      #
      # Rails resolves rescue_from handlers in REVERSE registration order (the
      # most-recently-registered matching handler wins), so the catch-all
      # StandardError handler must be registered FIRST — otherwise it would
      # shadow every more-specific handler below it, and e.g. a validation
      # failure would incorrectly render a generic 500 instead of a 422.

      rescue_from StandardError do |e|
        Rails.logger.error "Unhandled error: #{e.class} — #{e.message}"
        Rails.logger.error e.backtrace.first(10).join("\n")
        render_error("An unexpected error occurred",
                     :internal_server_error, code: "INTERNAL_ERROR")
      end

      rescue_from ActiveRecord::RecordNotFound do |e|
        render_error("Resource not found", :not_found, code: "RESOURCE_NOT_FOUND")
      end

      rescue_from ActiveRecord::RecordInvalid do |e|
        render_error(e.record.errors.full_messages.first,
                     :unprocessable_entity,
                     code: "VALIDATION_ERROR",
                     details: e.record.errors.as_json)
      end

      rescue_from ActionController::ParameterMissing do |e|
        render_error("Missing parameter: #{e.param}", :bad_request, code: "MISSING_PARAMETER")
      end

      rescue_from AASM::InvalidTransition do |e|
        render_error("Invalid status transition: #{e.message}",
                     :unprocessable_entity, code: "INVALID_TRANSITION")
      end

      rescue_from Pundit::NotAuthorizedError do |e|
        render_error("You are not authorized to perform this action",
                     :forbidden, code: "FORBIDDEN")
      end

      rescue_from ActsAsTenant::Errors::NoTenantSet do |e|
        render_error("Organization context required", :unauthorized, code: "NO_TENANT")
      end

      rescue_from ActionController::BadRequest do |e|
        render_error(e.message, :bad_request, code: "BAD_REQUEST")
      end

      private

      # ── SSO guard ─────────────────────────────────────────────────────────
      # Satu-satunya gerbang akses: sesi aplikasi dari SSO pusat.
      # Guard kanonis (exact-match, case-sensitive, default-deny, PM §5):
      #   role == 'admin' AND Array.isArray(scopes) AND scopes.include('UAMS')
      #   AND client binding == CLIENT_ID (sub lintas-client DITOLAK)
      # aud TIDAK menggagalkan guard (D-1 TANPA-AUD). Selain itu -> 403 + audit.
      # Tanpa/tak-valid sesi -> 401.
      def authenticate_sso!
        unless SsoConfig.session_configured?
          return render_error("SSO belum dikonfigurasi", :service_unavailable, code: "SSO_NOT_CONFIGURED")
        end

        session = read_sso_session
        user = session && sso_user(session)

        if user.nil?
          return render_error("Belum login. Masuk via SSO Nathara.",
                              :unauthorized, code: "SSO_UNAUTHORIZED")
        end

        # claimState 60 dtk (B-SIMRS-a): klaim yang ADA wajib valid & sub cocok.
        # Cookie absen = sesi lama/pasca-60 dtk -> guard sesi normal tetap jalan.
        return render_error("Klaim SSO tidak valid", :unauthorized, code: "SSO_STATE") if claim_rejected?(session)

        Current.api_key_name = nil
        @current_user = user
        session_data = session[:data]
        scopes = session_data["scopes"]
        client = session_data["client"].to_s
        @current_scope = session_data["scope"].to_s

        # Re-check mapping lokal per-TTL (single source = tabel users; edit
        # admin berlaku tanpa login ulang). Sliding TIDAK menggeser iat/hard_exp.
        if session[:recheck]
          fresh = User.find_by(id: user.id)
          if fresh.nil? || !fresh.active?
            ::Sso::Session.clear(cookies)
            return render_error("Akun tidak aktif", :forbidden, code: "SSO_ACCOUNT_INACTIVE")
          end
          @current_user = user = fresh
          ::Sso::Session.issue(cookies, user, scope: @current_scope, scopes: scopes, client: client,
                                          issued_at: session_data["iat"].to_i)
        end

        scope_uams = scopes.is_a?(Array) && scopes.include?(SsoConfig::APP_SCOPE)
        client_bound = client == SsoConfig::CLIENT_ID
        return if user.role == "admin" && scope_uams && client_bound

        Rails.logger.warn("sso-auth-reject reason=forbidden user_present=true " \
                          "role_admin=#{user.role == 'admin'} scope_uams=#{scope_uams} client_bound=#{client_bound}")
        begin
          ActivityLogService.log(action: "sso.login.denied", resource: user, user: user,
                                 metadata: { role: user.role, scope: @current_scope, client_bound: client_bound })
        rescue StandardError
          nil
        end
        render_error("Akun ini tidak memiliki akses UAMS. Hubungi admin.",
                     :forbidden, code: "SSO_ACCESS_DENIED")
      end

      def current_user = @current_user

      def read_sso_session
        ::Sso::Session.read(cookies)
      rescue ::Sso::Session::NotConfigured
        nil
      end

      # claimState (B-SIMRS-a): klaim rusak/kedaluwarsa/sub beda -> 401 SSO_STATE.
      def claim_rejected?(session)
        return false if ::Sso::Claim.accepts?(cookies, sub: session[:data]["sub"].to_s)

        ::Sso::Claim.clear(cookies)
        Rails.logger.warn("sso-auth-reject reason=state claim_present=true claim_valid=false")
        true
      end

      def sso_user(session)
        user = User.find_by(id: session[:data]["uid"])
        (user if user&.active?)
      end

      def set_current_context
        Current.user       = current_user
        Current.request_ip = request.remote_ip
        ActsAsTenant.current_tenant = current_organization
        Current.hidden_location_ids = SiteAccess.hidden_location_ids(current_user)
      end

      # What the server words for a person (emails sent while they act, messages it writes) comes in their language.
      def use_language(&)
        Locales.with_user(current_user, &)
      end

      # Dates the client sends without an offset (report ranges, filters) mean the
      # company's local time, not the server's.
      def use_organization_time_zone(&)
        Time.use_zone(SiteAccess.time_zone(current_user), &)
      end

      def current_organization
        current_user&.organization
      end

      # ── Response helpers ─────────────────────────────────────────────────

      def render_success(data, status: :ok)
        render json: {
          success: true,
          data:    data,
          meta:    response_meta
        }, status: status
      end

      def render_error(message, status, code: "ERROR", details: nil)
        payload = {
          success: false,
          error:   { code: code, message: message },
          meta:    response_meta
        }
        payload[:error][:details] = details if details
        render json: payload, status: status
      end

      def render_paginated(records, blueprint, key:, view: nil)
        pagy, items = pagy(records)
        render json: {
          success: true,
          key =>   blueprint.render_as_hash(items, **(view ? { view: view } : {})),
          meta:    response_meta.merge(pagination: pagy_metadata_response(pagy))
        }
      end

      def response_meta
        { request_id: @request_id, timestamp: Time.current.iso8601 }
      end

      def pagy_metadata_response(pagy)
        {
          current_page: pagy.page,
          total_pages:  pagy.pages,
          total_count:  pagy.count,
          per_page:     pagy.limit
        }
      end

      # ── Lograge payload ──────────────────────────────────────────────────

      def append_info_to_payload(payload)
        super
        payload[:request_id]      = @request_id
        payload[:user_id]         = current_user&.id
        payload[:organization_id] = current_organization&.id
      end
    end
  end
end
