class ApplicationController < ActionController::API
  # Sesi SSO "uams-sso" = cookie signed httpOnly. App API-only (tanpa session
  # middleware) tetap butuh helper `cookies` → include eksplisit per controller.
  include ActionController::Cookies
  include Pagy::Backend
  include SecureHeaders if defined?(SecureHeaders)

  before_action :set_request_id

  private

  def set_request_id
    @request_id = request.headers["X-Request-ID"].presence || SecureRandom.uuid
    response.set_header("X-Request-ID", @request_id)
  end
end
