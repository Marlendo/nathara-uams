require "rails_helper"

# Nathara UAMS — STAGING = PROD-efektif. Compose app SAJA (web/api/sidekiq +
# mqtt broker); DB/cache reuse cluster sentral, storage R2. DILARANG service
# db/postgres, redis, s3 per-app (lihat plan SA-UAMS §Infra + PM-UAMS §scope).
RSpec.describe "The production stack" do
  def read(path) = Rails.root.join(path).read

  let(:compose)     { YAML.safe_load(read("docker-compose.prod.yml"), aliases: true) }
  let(:dev_compose) { YAML.safe_load(read("docker-compose.yml"), aliases: true) }
  let(:services)    { compose.fetch("services") }
  let(:env_example) { read(".env.example") }
  let(:nginx)       { read("apps/web/nginx.conf") }

  def location(name)
    nginx[/^\s*location\s+#{Regexp.escape(name)}\s*\{(.*?)^    \}/m, 1] || raise("no location #{name} in nginx.conf")
  end

  describe "docker-compose.prod.yml" do
    it "is app-only: no per-app db/postgres, redis or s3 storage" do
      expect(services.keys).to contain_exactly("web", "https", "api", "sidekiq", "mqtt")
      images = services.values.map { |s| s["image"].to_s }.join("\n")
      expect(images).not_to match(/postgres|redis|seaweedfs|minio/i)
    end

    it "waits only for services that exist, and for a health check only where the service has one" do
      services.each do |name, service|
        Array(service["depends_on"]).each do |target, rule|
          expect(services).to have_key(target), "#{name} waits for #{target}, which is not a service"
          next unless rule.is_a?(Hash) && rule["condition"] == "service_healthy"

          expect(services[target]).to have_key("healthcheck"),
                                      "#{name} waits for #{target} to be healthy, but #{target} has no health check"
        end
      end
    end

    it "publishes the web front door, the HTTPS one and the sensor broker to the network, and nothing else" do
      published = services.transform_values { |service| Array(service["ports"]).map { |port| port.to_s.rpartition(":").first } }
      published.reject! { |_, ports| ports.empty? }

      expect(published.keys).to contain_exactly("web", "mqtt", "https")
      expect(published["web"]).to eq(["${HTTP_BIND:-0.0.0.0}:${HTTP_PORT:-80}"])
      expect(published["mqtt"]).to eq(["1883"])
      expect(published["https"]).to eq(["${HTTPS_HTTP_PORT:-80}", "${HTTPS_PORT:-443}"])
    end

    it "is complete by itself: it names the project, joins the sentral network, and no service extends another file" do
      expect(compose["name"]).to eq("nathara-uams")
      expect(services.values.flat_map(&:keys)).not_to include("extends")
      expect(compose.dig("networks", "staging-shared", "external")).to be(true)
      %w[api sidekiq web].each do |name|
        expect(Array(services[name]["networks"])).to include("staging-shared")
      end
    end

    it "points the database and cache at the sentral cluster, never a per-app service" do
      env = services["api"]["environment"]
      expect(env["DATABASE_URL"].to_s).not_to include("@db/", "@db:", "fixflow_production")
      expect(env["DATABASE_URL"].to_s).to match(/DATABASE_URL/)
      expect(env["REDIS_URL"].to_s).to include("staging-redis")
      expect(env["REDIS_URL"].to_s).not_to include("@redis")
    end

    it "stores objects in R2 PROD bucket nathara-uams, never a per-app s3" do
      env = services["api"]["environment"]
      expect(env["R2_BUCKET"].to_s).to include("nathara-uams")
      expect(env.keys.grep(/\AMINIO_/)).to eq([])
      expect(env["MINIO_ENDPOINT"]).to be_nil
    end

    it "keeps demo/phone-home/AI off and SSO env-driven" do
      env = services["api"]["environment"]
      expect(env["SEED_DB"]).to eq("false")
      expect(env["FIXFLOW_UPDATE_CHECK"]).to eq("false")
      expect(env["AI_ENABLED"]).to eq("false")
      %w[SUPABASE_JWKS_URL SUPABASE_JWT_ISS SUPABASE_JWT_AUD UAMS_APP_SECRET].each do |name|
        expect(env[name].to_s).to include(name)
      end
      expect(env.keys.grep(/DEVISE_JWT/)).to eq([])
    end

    it "gives the api and the worker the same settings, from .env first" do
      expect(services["api"]["env_file"]).to eq(".env")
      expect(services["sidekiq"]["env_file"]).to eq(".env")
      expect(services["sidekiq"]["environment"]).to eq(services["api"]["environment"])
    end

    it "shows the api and the worker the plugins folder of the install, read-only, so both can run the plugins" do
      plugins = "./plugins:/app/plugins:ro"

      expect(services["api"]["volumes"]).to include(plugins)
      expect(services["sidekiq"]["volumes"]).to include(plugins)
      expect(YAML.safe_load(read("docker-compose.yml"), aliases: true)["services"].values_at("api", "sidekiq").pluck("volumes"))
        .to all(include(plugins))
      expect(read("plugins/README.md")).to include("plugin.rb")
    end

    it "lets the api reach a model run on the same machine at host.docker.internal (Linux needs it said), for the local AI choice" do
      expect(services["api"]["extra_hosts"]).to eq(["host.docker.internal:host-gateway"])
    end

    it "writes the broker's password file where the broker's configuration reads it" do
      path = read("config/mosquitto/mosquitto.conf")[/^password_file\s+(\S+)/, 1]
      command = services["mqtt"]["command"].join(" ")

      expect(path).to be_present
      expect(command).to include("mosquitto_passwd -b -c #{path}")
      expect(command).to include("chown mosquitto:mosquitto #{path}") # it runs as that user, and the file is made by root
      expect(command).to include("rm -f #{path}") # a restarted container keeps the old file; mosquitto_passwd will not overwrite it
    end
  end

  describe "docker-compose.yml (development, sentral-ready)" do
    it "is app-only too: api + sidekiq on the sentral network, no db/redis/s3" do
      dev_services = dev_compose.fetch("services")
      expect(dev_services.keys).to contain_exactly("api", "sidekiq")
      images = dev_services.values.map { |s| s["image"].to_s }.join("\n")
      expect(images).not_to match(/postgres|redis|seaweedfs|minio/i)
      expect(dev_compose.dig("networks", "staging-shared", "external")).to be(true)
    end
  end

  describe "settings" do
    it "has every setting the prod compose file reads in .env.example, and every setting compose requires filled in by hand" do
      text = read("docker-compose.prod.yml")
      read_by_compose = text.scan(/\$\{([A-Z][A-Z0-9_]*)/).flatten.uniq
      listed = env_example.scan(/^#?\s*([A-Z][A-Z0-9_]*)=/).flatten
      required = text.scan(/\$\{([A-Z][A-Z0-9_]*):\?/).flatten.uniq

      expect(read_by_compose - listed).to eq([])
      required.each do |name|
        expect(env_example).to match(/^#{name}=/), "#{name} is required by the compose file, so .env.example must list it uncommented"
      end
    end

    it "sets nothing in either compose file that the app never reads" do
      files = %w[app config lib bin db].flat_map { |dir| Dir[Rails.root.join(dir, "**/*").to_s] }.select { |file| File.file?(file) }
      source = files.map { |file| File.read(file) }.join("\n")
      names = (services["api"]["environment"].keys + dev_compose["services"]["api"]["environment"].keys +
               dev_compose["services"]["sidekiq"]["environment"].keys).uniq

      unread = names.reject { |name| name == "RAILS_ENV" || source.include?(name) } # Rails itself reads RAILS_ENV
      expect(unread).to eq([]), "set in a compose file but read nowhere: #{unread.join(', ')}"
    end
  end
end
