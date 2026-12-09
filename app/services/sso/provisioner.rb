module Sso
  # Auto-provision dari klaim JWT prod yang SUDAH terverifikasi.
  #
  # Kontrak FINAL PM §5 TODO-SSO-2: klaim `scopes` = JSON array of strings,
  # mentah ["UAMS"]; `role` = string "admin". Scope absen = DENY (TANPA fallback
  # default-UAMS). Guard kanonis dijalankan SEBELUM apa pun: array + include
  # UAMS + role admin + client binding, else 403 + audit "sso-auth-reject".
  #
  # Urutan: guard -> supabase_sub -> email (taut sekali + audit) -> buat baru
  # HANYA bila guard terpenuhi. Klaim email BOLEH absen (sub SKIP dulu):
  # fallback linking manual oleh admin, JANGAN blokir.
  class Provisioner
    class Denied < StandardError
      attr_reader :reason
      def initialize(reason) = (@reason = reason; super(reason))
    end
    class Misconfigured < StandardError; end

    Result = Struct.new(:user, :linked, :created, :scope, :scopes, :client, keyword_init: true)

    def self.call!(payload)
      sub = payload["sub"].to_s.strip.presence
      raise Denied, "sub-missing" if sub.nil?

      email = payload["email"].to_s.strip.presence
      name = payload["name"].to_s.strip.presence

      # Guard default-deny: jangan sync/link/provision apa pun sebelum lolos.
      role = map_role(read_claim(payload, SsoConfig.role_claim))
      scopes = normalize_scopes!(payload["scopes"].nil? ? payload[:scopes] : payload["scopes"])
      client = client_binding!(payload)
      unless role == "admin" && scopes.include?(SsoConfig::APP_SCOPE)
        Rails.logger.warn("sso-auth-reject reason=forbidden sub_present=#{sub.present?} " \
                          "role_admin=#{role == 'admin'} scope_uams=#{scopes.include?(SsoConfig::APP_SCOPE)}")
        raise Denied, "forbidden"
      end

      if (user = User.find_by(supabase_sub: sub))
        sync_mapping!(user, role: role, sso_role_raw: raw_role(payload))
        return result(user: user, linked: false, created: false, scopes: scopes, client: client)
      end

      if email && (user = User.find_by(email: email))
        user.update!(supabase_sub: sub)
        ActivityLogService.log(action: "sso.account.linked", resource: user, user: user,
                               metadata: { via: "email", role: role, scope: SsoConfig::APP_SCOPE, client: client })
        sync_mapping!(user, role: role, sso_role_raw: raw_role(payload))
        return result(user: user, linked: true, created: false, scopes: scopes, client: client)
      end

      organization = default_organization!
      first_name, last_name = split_name(name || email.to_s.split("@").first.to_s)
      user = User.new(
        email: email, supabase_sub: sub, role: role,
        first_name: first_name.presence || "UAMS",
        last_name: last_name.presence || "Admin",
        organization: organization
      )
      user.skip_password_policy = true if user.respond_to?(:skip_password_policy=)
      user.save!
      user.update_column(:sso_role_raw, raw_role(payload)) if user.has_attribute?(:sso_role_raw) # rubocop:disable Rails/SkipsModelValidations
      ActivityLogService.log(action: "sso.account.provisioned", resource: user, user: user,
                             metadata: { sub: sub, role: role, scope: SsoConfig::APP_SCOPE, client: client })
      result(user: user, linked: false, created: true, scopes: scopes, client: client)
    end

    # Klaim scopes WAJIB array of strings; elemen persis "UAMS" (case-sensitive,
    # TANPA strip). String mentah "UAMS", "UAMS lain", array berisi non-string,
    # dan scope absen/kosong = DENY. Tidak ada fallback ke APP_SCOPE.
    def self.normalize_scopes!(raw)
      raise Denied, "scope-missing" if raw.nil?
      raise Denied, "scope-not-array" unless raw.is_a?(Array)
      raise Denied, "scope-empty" if raw.empty?
      raise Denied, "scope-not-string" unless raw.all? { |value| value.is_a?(String) }
      raise Denied, "scope-uams-absent" unless raw.include?(SsoConfig::APP_SCOPE)

      raw
    end

    # `aud` = clientId penerbit. D-1 TANPA-AUD tetap berlaku: aud absen TIDAK
    # menggagalkan guard (hanya audit). Bila aud hadir sebagai string dan BEDA
    # dari client UAMS, itu penanda sub lintas-client -> DENY via client binding.
    # TIDAK memakai verifikasi aud / penolakan di TokenVerifier.
    def self.client_binding!(payload)
      aud = payload["aud"]
      aud = payload[:aud] if aud.nil?
      if aud.is_a?(String) && aud.strip.present? && aud.strip != SsoConfig::CLIENT_ID
        Rails.logger.warn("sso-auth-reject reason=client-mismatch aud_present=true")
        raise Denied, "client-mismatch"
      end
      Rails.logger.info("[SSO] client-binding client=#{SsoConfig::CLIENT_ID} aud_present=#{aud.present?}")
      SsoConfig::CLIENT_ID
    end

    def self.result(user:, linked:, created:, scopes:, client:)
      Result.new(user: user, linked: linked, created: created,
                 scope: SsoConfig::APP_SCOPE, scopes: scopes, client: client)
    end

    def self.map_role(raw)
      r = raw.to_s.strip
      SsoConfig::KNOWN_ROLES.include?(r) ? r : "requester"
    end

    # Mendukung path bertitik ("app_metadata.role") + fallback pola umum Supabase.
    def self.read_claim(payload, dotted)
      keys = dotted.to_s.split(".")
      node = payload
      keys.each do |k|
        return nil unless node.is_a?(Hash)

        node = node[k].nil? ? node[k.to_sym] : node[k]
      end
      return node if node.present?

      # Fallback pola umum: app_metadata -> user_metadata -> top-level.
      %w[app_metadata user_metadata].each do |ns|
        next unless payload[ns].is_a?(Hash)

        v = payload[ns][keys.last] || payload[ns][keys.last.to_sym]
        return v if v.present?
      end
      nil
    end

    def self.raw_role(payload) = (read_claim(payload, SsoConfig.role_claim) || payload["role"]).to_s.strip.presence

    def self.sync_mapping!(user, role:, sso_role_raw:)
      attrs = {}
      attrs[:role] = role if SsoConfig::KNOWN_ROLES.include?(role) && user.role != role
      attrs[:sso_role_raw] = sso_role_raw if user.has_attribute?(:sso_role_raw) && sso_role_raw.present?
      user.update!(attrs) if attrs.any?
    end

    # Tenant bare-domain: single-org deployment -> organisasi default tunggal.
    # >1 org -> ambil pertama + audit + peringatan. DILARANG tebak dari header.
    def self.default_organization!
      org = Organization.the_company
      raise Misconfigured, "belum ada organisasi (seed admin awal belum jalan)" if org.nil?

      if Organization.count > 1
        Rails.logger.warn("[SSO] >1 organisasi (#{Organization.count}); memakai org default ##{org.id} untuk tenant bare-domain")
      end
      org
    end

    def self.split_name(full)
      parts = full.to_s.strip.split(/\s+/, 2)
      [parts[0].to_s, parts[1].to_s]
    end
    private_class_method :read_claim, :raw_role, :sync_mapping!, :default_organization!, :split_name,
                         :normalize_scopes!, :client_binding!, :result
  end
end
