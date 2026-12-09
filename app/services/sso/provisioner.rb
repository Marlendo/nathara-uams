module Sso
  # Auto-provision dari klaim JWT prod yang SUDAH terverifikasi.
  #
  # Urutan: supabase_sub -> email (taut sekali + audit) -> buat baru HANYA bila
  # klaim memenuhi guard (role admin + scope UAMS), else 403 + audit
  # "sso.login.denied". Klaim email BOLEH absen (sub SKIP dulu): fallback
  # linking manual oleh admin, JANGAN blokir.
  class Provisioner
    class Denied < StandardError
      attr_reader :reason
      def initialize(reason) = (@reason = reason; super(reason))
    end
    class Misconfigured < StandardError; end

    Result = Struct.new(:user, :linked, :created, keyword_init: true)

    def self.call!(payload)
      sub = payload["sub"].to_s.strip.presence
      raise Denied, "klaim sub absen" if sub.nil?

      email = payload["email"].to_s.strip.presence
      role = map_role(read_claim(payload, SsoConfig.role_claim))
      scope = read_claim(payload, SsoConfig.scope_claim).to_s.strip.presence || SsoConfig::APP_SCOPE
      name = payload["name"].to_s.strip.presence

      if (user = User.find_by(supabase_sub: sub))
        sync_mapping!(user, role: role, scope: scope, sso_role_raw: raw_role(payload))
        return Result.new(user: user, linked: false, created: false)
      end

      if email && (user = User.find_by(email: email))
        user.update!(supabase_sub: sub)
        ActivityLogService.log(action: "sso.account.linked", resource: user, user: user,
                               metadata: { via: "email", role: role, scope: scope })
        sync_mapping!(user, role: role, scope: scope, sso_role_raw: raw_role(payload))
        return Result.new(user: user, linked: true, created: false)
      end

      # Akun baru: default-deny kecuali guard terpenuhi. Audit via log terstruktur
      # (belum ada org/user untuk ActivityLog).
      unless role == "admin" && scope == SsoConfig::APP_SCOPE
        Rails.logger.warn("sso-auth-reject reason=forbidden sub_present=#{sub.present?} role_admin=#{role == 'admin'}")
        raise Denied, "akun SSO tidak memiliki akses UAMS"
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
                             metadata: { sub: sub, role: role, scope: scope })
      Result.new(user: user, linked: false, created: true)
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

    def self.sync_mapping!(user, role:, scope:, sso_role_raw:)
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
    private_class_method :read_claim, :raw_role, :sync_mapping!, :default_organization!, :split_name
  end
end
