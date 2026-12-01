# Sesi SSO aplikasi: cookie signed "uams-sso" (tanpa Devise/JWT-lokal).
# Guard server: role admin + scope UAMS (exact-match, default-deny).
module JwtHelpers
  def auth_headers_for(user, scope: "UAMS")
    secret = ENV.fetch("UAMS_APP_SECRET")
    data = {
      "uid" => user.id,
      "sub" => user.supabase_sub,
      "role" => user.role,
      "scope" => scope,
      "iat" => Time.current.to_i,
      "exp" => 1.hour.from_now.to_i,
      "rck" => 1.hour.from_now.to_i
    }
    signed = ActiveSupport::MessageVerifier.new(secret, digest: "SHA256", serializer: JSON).generate(data)
    { "Cookie" => "uams-sso=#{signed}" }
  end
end

RSpec.configure do |config|
  config.include JwtHelpers, type: :request
end
