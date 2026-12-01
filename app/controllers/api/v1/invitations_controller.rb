module Api
  module V1
    # Undangan TANPA password (ADAPT SSO): token emailed menautkan klaim/akun
    # SSO (anchor supabase_sub/email), sekali-pakai, TTL 7 hari. Penerima
    # menekan link -> accept menandai undangan diterima -> login via SSO pusat
    # (provision/linking otomatis di Sso::Provisioner via email).
    class InvitationsController < Api::V1::BaseController
      skip_before_action :authenticate_sso!
      skip_before_action :set_current_context
      before_action :set_invited_user

      # GET /api/v1/invitations/:token
      def show
        render json: {
          email:             @user.email,
          first_name:        @user.first_name,
          last_name:         @user.last_name,
          role:              @user.role,
          organization_name: @user.organization.name
        }
      end

      # POST /api/v1/invitations/:token/accept — TANPA password.
      def accept
        @user.accept_invitation_sso!
        render json: { message: "Undangan diterima. Masuk via SSO Nathara untuk mulai." }
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      private

      # Unknown, used and expired tokens all look the same, so a token cannot be probed.
      def set_invited_user
        @user = User.find_by_invitation_token(params[:token])
        return if @user&.invitation_pending? && !@user.invitation_expired?

        render_error("This invitation is invalid or has expired. Ask your administrator for a new one.",
                     :not_found, code: "INVITATION_INVALID")
      end
    end
  end
end
