require "rails_helper"

# Fake cookie jar untuk Sso::Session (cukup []/[]=/delete, tanpa request Rails).
class Sec0006FakeCookies
  def initialize = (@values = {})

  def [](key) = @values[key] # rubocop:disable Rails/Delegate -- fake cookie jar

  def []=(key, value)
    @values[key] = value.is_a?(Hash) ? value[:value] : value
  end

  def delete(key, **) = @values.delete(key)
end

RSpec.describe "SSO SEC-0006 — scopes plural, default-deny, client binding, hard_exp" do # rubocop:disable RSpec/DescribeClass -- scope lintas service
  let(:payload) do
    {
      "iss" => "https://sso.nathara.ac.id",
      "sub" => "sub-uams-1",
      "role" => "admin",
      "scopes" => ["UAMS"],
      "aud" => SsoConfig::CLIENT_ID
    }
  end

  describe "kontrak klaim (PM §5 TODO-SSO-2 FINAL)" do
    it "memakai key scopes PLURAL sebagai nama klaim" do
      expect(SsoConfig.scope_claim).to eq("scopes")
    end
  end

  describe Sso::Provisioner do
    it "scope absen = DENY (TANPA fallback APP_SCOPE)" do
      expect { described_class.call!(payload.except("scopes")) }
        .to raise_error(Sso::Provisioner::Denied) { |e| expect(e.reason).to eq("scope-missing") }
    end

    it 'scope string mentah "UAMS" = DENY (bukan JSON array)' do
      expect { described_class.call!(payload.merge("scopes" => "UAMS")) }
        .to raise_error(Sso::Provisioner::Denied) { |e| expect(e.reason).to eq("scope-not-array") }
    end

    it 'scope array ["UAMS lain"] = DENY (exact-match)' do
      expect { described_class.call!(payload.merge("scopes" => ["UAMS lain"])) }
        .to raise_error(Sso::Provisioner::Denied) { |e| expect(e.reason).to eq("scope-uams-absent") }
    end

    it "scope array berisi elemen non-string = DENY" do
      expect { described_class.call!(payload.merge("scopes" => ["UAMS", 1])) }
        .to raise_error(Sso::Provisioner::Denied) { |e| expect(e.reason).to eq("scope-not-string") }
    end

    it "sub lintas-client (aud client lain) = DENY via client binding" do
      expect { described_class.call!(payload.merge("aud" => "client-lain")) }
        .to raise_error(Sso::Provisioner::Denied) { |e| expect(e.reason).to eq("client-mismatch") }
    end

    it "TANPA aud tetap lolos (D-1 TANPA-AUD): aud bukan fail-gate" do
      without_aud = payload.except("aud")
      expect(described_class.send(:client_binding!, without_aud)).to eq(SsoConfig::CLIENT_ID)
    end

    it "scopes terverifikasi diteruskan ke Result (scope/scopes/client)" do
      user = User.new(id: 7, email: "admin@uams", role: "admin", supabase_sub: "sub-uams-1",
                      sso_role_raw: "admin")
      allow(User).to receive(:find_by).with(supabase_sub: "sub-uams-1").and_return(user)
      allow(user).to receive(:update!)

      result = described_class.call!(payload)

      expect(result.user).to eq(user)
      expect(result.scope).to eq(SsoConfig::APP_SCOPE)
      expect(result.scopes).to eq(["UAMS"])
      expect(result.client).to eq(SsoConfig::CLIENT_ID)
    end
  end

  describe Sso::Session do
    let(:cookies) { Sec0006FakeCookies.new }
    let(:user) { Struct.new(:id, :supabase_sub, :role).new(7, "sub-uams-1", "admin") }
    let(:issue_args) { { scope: "UAMS", scopes: ["UAMS"], client: SsoConfig::CLIENT_ID } }

    it "sliding TIDAK menggeser iat/hard_exp dan exp tidak melampaui hard_exp" do
      first = described_class.issue(cookies, user, **issue_args)
      travel_to(20.hours.from_now) do
        slid = described_class.issue(cookies, user, **issue_args, issued_at: first["iat"])
        expect(slid["iat"]).to eq(first["iat"])
        expect(slid["hard_exp"]).to eq(first["hard_exp"])
        expect(slid["exp"]).to eq(slid["hard_exp"])
        expect(described_class.read(cookies)).not_to be_nil
      end
    end

    it "sesi ditolak setelah batas absolut 24 jam" do
      first = described_class.issue(cookies, user, **issue_args)
      travel_to(20.hours.from_now) do
        described_class.issue(cookies, user, **issue_args, issued_at: first["iat"])
      end
      travel_to(24.hours.from_now + 1.second) do
        expect(described_class.read(cookies)).to be_nil
      end
    end

    it "client binding tersimpan di sesi" do
      data = described_class.issue(cookies, user, **issue_args)
      expect(data["client"]).to eq(SsoConfig::CLIENT_ID)
      expect(data["scopes"]).to eq(["UAMS"])
    end
  end
end
