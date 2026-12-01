namespace :fixflow do
  # Seed admin awal TANPA password (auth lokal DIMATIKAN total; login via SSO
  # pusat Nathara, linking otomatis via email di Sso::Provisioner).
  # Usage: rails fixflow:create_admin[email,org_name]
  desc "Create initial admin user without password (SSO login) — usage: rails fixflow:create_admin[email,org_name]"
  task :create_admin, %i[email org_name] => :environment do |_t, args|
    args.with_defaults(email: "admin@uams.nathara.ac.id", org_name: "Nathara UAMS")
    email = args[:email].to_s.strip.downcase
    abort "Give the email: rails \"fixflow:create_admin[admin@uams.nathara.ac.id,Nathara UAMS]\"" if email.blank?
    ActsAsTenant.without_tenant do
      # One install serves one company: refuse to create a second.
      abort "Setup is already complete (#{Organization.first.name}). Not creating another company." if Organization.setup_complete?

      org  = Organization.create!(name: args[:org_name], subdomain: args[:org_name].parameterize)
      user = User.create!(
        email:        email,
        first_name:   "Admin",
        last_name:    "User",
        role:         :admin,
        organization: org,
        jti:          SecureRandom.uuid # kolom legasi devise-jwt (NOT NULL); sesi SSO tidak memakainya
      )
      puts "Created organization: #{org.name} (id: #{org.id})"
      puts "Created admin user:   #{user.email} (no local password — sign in via SSO Nathara)"
    end
  end
end
