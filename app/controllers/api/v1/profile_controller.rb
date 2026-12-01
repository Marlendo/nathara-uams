module Api
  module V1
    # The signed-in user's own profile. Email stays read-only here: changing it would
    # need a confirmation step this app does not have yet. Kredensial (password,
    # 2FA lokal) DIMATIKAN total: akun dikelola via SSO pusat Nathara.
    class ProfileController < Api::V1::BaseController
      # GET /api/v1/profile
      def show
        render json: { user: serialized_user }
      end

      # PATCH /api/v1/profile
      def update
        current_user.update!(profile_params)
        render json: { user: serialized_user }
      end

      private

      def profile_params
        params.expect(user: %i[full_name phone job_title department locale])
      end

      def serialized_user
        UserBlueprint.render_as_hash(current_user, view: :extended)
      end
    end
  end
end
