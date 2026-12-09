require "rails_helper"

# Fake cookie jar untuk service SSO — cukup []/[]=/delete, tanpa request Rails.
class Modul1FakeCookies
  attr_reader :options

  def initialize
    @values = {}
    @options = {}
  end

  def [](key) = @values[key] # rubocop:disable Rails/Delegate -- fake cookie jar, bukan delegasi nyata

  def []=(key, value)
    @values[key] = value.is_a?(Hash) ? value[:value] : value
    @options[key] = value.is_a?(Hash) ? value : {}
  end

  def delete(key, **) = @values.delete(key)
end

RSpec.describe "SSO modul-1 — edge exchange, scope kosong, flow 3x, claimState" do # rubocop:disable RSpec/DescribeClass -- scope lintas service
  let(:cookies) { Modul1FakeCookies.new }
  let(:edge_url) { "https://api.nathara.ac.id/functions/v1/sso-token" }

  describe SsoConfig do
    it "mengosongkan scope authorize dan menetapkan TTL klaim 60 dtk" do
      expect(SsoConfig::AUTHORIZE_SCOPE).to eq("")
      expect(SsoConfig::CLAIM_TTL).to eq(60)
      expect(SsoConfig::REDIRECT_URI).to eq("https://uams.nathara.ac.id/auth/callback")
    end
  end

  describe Sso::CodeExchanger do
    before do
      allow(SsoConfig).to receive_messages(token_url: edge_url, anon_key: "anon-test")
    end

    it "POST ke edge sso-token dengan body authorization_code + client_id + redirect_uri (tanpa query/GoTrue)" do # rubocop:disable RSpec/ExampleLength -- assertions kontrak lengkap
      stub_request(:post, edge_url)
        .to_return(status: 200, body: { access_token: "token-test", sub: "sub-1" }.to_json,
                   headers: { "Content-Type" => "application/json" })

      result = described_class.call!(code: "code-test", verifier: "verifier-test")

      expect(result).to eq(access_token: "token-test", sub: "sub-1")
      expect(WebMock).to(have_requested(:post, edge_url).with { |req|
        body = JSON.parse(req.body)
        query = req.uri.query.to_s
        apikey = req.headers["Apikey"] || req.headers["apikey"]
        apikey == "anon-test" &&
          query.empty? &&
          body["grant_type"] == "authorization_code" &&
          body["client_id"] == "uams" &&
          body["redirect_uri"] == "https://uams.nathara.ac.id/auth/callback" &&
          body["code"] == "code-test" &&
          body["code_verifier"] == "verifier-test" &&
          !body.key?("auth_code")
      })
    end

    it "fail-closed 503 bila URL tukar-code kosong" do
      allow(SsoConfig).to receive(:token_url).and_return(nil)
      expect { described_class.call!(code: "c", verifier: "v") }
        .to raise_error(Sso::CodeExchanger::NotConfigured)
    end
  end

  describe Sso::Flow do
    it "consume sekali-pakai dan reissue tidak menghidupkan flow yang sudah dipakai" do
      described_class.issue(cookies, state: "s", verifier: "v", next_path: "/app")
      expect(cookies.options[SsoConfig::FLOW_COOKIE][:max_age]).to eq(600)
      expect(described_class.read(cookies)).to include("state" => "s")

      flow = described_class.consume(cookies)
      expect(flow).to include("state" => "s")
      expect(described_class.read(cookies)).to be_nil

      described_class.reissue(cookies, flow)
      expect(cookies.options[SsoConfig::FLOW_COOKIE][:max_age]).to eq(600)
      expect(described_class.read(cookies)).to be_nil
    end
  end

  describe Sso::Claim do
    it "signed 60 dtk, sub cocok, dan cookie absen tidak memblokir sesi lama" do
      described_class.issue(cookies, sub: "sub-1")
      expect(cookies.options[SsoConfig::CLAIM_COOKIE][:max_age]).to eq(60)
      expect(described_class.accepts?(cookies, sub: "sub-1")).to be(true)
      expect(described_class.accepts?(cookies, sub: "sub-lain")).to be(false)

      travel_to(61.seconds.from_now) do
        expect(described_class.accepts?(cookies, sub: "sub-1")).to be(false)
      end

      described_class.clear(cookies)
      expect(described_class.accepts?(cookies, sub: "sub-1")).to be(true)
    end
  end

  describe "endpoint SSO", type: :request do
    before do
      allow(SsoConfig).to receive_messages(configured?: true, session_configured?: true)
    end

    it "initiate 302 berkonteks TANPA scope" do
      get "/api/v1/sso/login", params: { next: "/app/assets" }

      expect(response).to have_http_status(:found)
      location = response.headers["Location"]
      expect(location).to include("client_id=uams")
      expect(location).to include("code_challenge_method=S256")
      expect(location).to include(ERB::Util.url_encode(SsoConfig::REDIRECT_URI))
      expect(location).not_to include("scope=")
      expect(response.headers["Set-Cookie"]).to include("uams-sso-flow")
      expect(response.headers["Set-Cookie"].downcase).to include("max-age=600")
    end

    it "me tanpa sesi menjawab 401" do
      get "/api/v1/sso/me"
      expect(response).to have_http_status(:unauthorized)
      expect(JSON.parse(response.body).dig("error", "code")).to eq("SSO_UNAUTHORIZED")
    end

    it "session tanpa code menjawab 400" do
      post "/api/v1/sso/session", params: {}
      expect(response).to have_http_status(:bad_request)
      expect(JSON.parse(response.body).dig("error", "code")).to eq("SSO_CODE_MISSING")
    end
  end
end
