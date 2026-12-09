module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
    end

    private

    # Live-update memakai sesi aplikasi SSO (cookie signed "uams-sso"), bukan
    # lagi JWT Devise (dimatikan total). Guard sama dengan request biasa:
    # user aktif + role admin + scopes array mengandung UAMS + client binding.
    def find_verified_user
      return reject_unauthorized_connection unless SsoConfig.session_configured?

      session = ::Sso::Session.read(cookies)
      user = session && User.find_by(id: session[:data]["uid"])
      scopes = session && session[:data]["scopes"]
      client = session && session[:data]["client"].to_s

      ok = user&.active? &&
           user.role == "admin" &&
           scopes.is_a?(Array) &&
           scopes.include?(SsoConfig::APP_SCOPE) &&
           client == SsoConfig::CLIENT_ID
      ok ? user : reject_unauthorized_connection
    rescue ::Sso::Session::NotConfigured
      reject_unauthorized_connection
    end
  end
end
