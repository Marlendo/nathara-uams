Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # ActionCable
  mount ActionCable.server => "/cable"

  # ── SSO pusat Nathara (PKCE berkonteks S256): satu-satunya jalan masuk user ──
  # Devise/sessions/registrations/password/2FA/direktori DIMATIKAN TOTAL.
  # GET sso/login -> 302 berkonteks ke /login IdP (client_id/redirect_uri/
  #   state/code_challenge S256, TANPA scope) + cookie flow "uams-sso-flow"
  #   (3x Max-Age=600, sekali-pakai)
  # POST sso/session -> penukar-code BFF {code,state} via EDGE sso-token
  #   -> provision -> cookie "uams-sso" + "uams-sso-claim" 60 dtk
  namespace :api do
    namespace :v1 do
      namespace :sso do
        get "login", to: "sessions#login"
        post "session", to: "sessions#create"
        get "me", to: "sessions#me"
        delete "logout", to: "sessions#destroy"
      end
    end
  end

  namespace :api do
    namespace :v1 do
      get "auth/me", to: "auth/profile#show"

      # The public API: for the company's other programs, signed in with an API key (see docs/public-api.md)
      namespace :open do
        get "me", to: "me#show"
        get "openapi", to: "openapi#show", defaults: { format: "json" }
        resources :work_orders, only: %i[index show create update] do
          post :transitions, on: :member
        end
        resources :assets, only: %i[index show create update]
        resources :locations, only: %i[index show]
        resources :parts, only: %i[index show]
      end

      # Where messages go when things happen (administrators): see docs/public-api.md
      resources :webhooks, only: %i[index show create update destroy] do
        member do
          post :rotate_secret
          post :enable
          post :test
        end
        post :redeliver, on: :collection, path: "deliveries/:id/redeliver"
      end

      # Company settings: anyone signed in can read them, only admins change them
      resource :organization_settings, only: %i[show update], controller: "organization_settings"
      resource :branding, only: %i[show update], controller: "branding"
      resource :notification_preferences, only: %i[show update], controller: "notification_preferences"
      resource :localization_settings, only: %i[show update], controller: "localization_settings"

      # Push notifications to this person's browsers (Web Push): the server's public key and the browsers subscribed, a
      # browser subscribing or stopping, and a test message
      get    "push_subscriptions",      to: "push_subscriptions#index"
      post   "push_subscriptions",      to: "push_subscriptions#create"
      delete "push_subscriptions",      to: "push_subscriptions#destroy"
      post   "push_subscriptions/test", to: "push_subscriptions#test"

      # Example data to look around in, and the first things to do
      get  "getting_started",         to: "getting_started#show"
      post "getting_started/dismiss", to: "getting_started#dismiss"

      # Bring assets, locations or parts in from a CSV file
      get  "imports/:kind/template", to: "imports#template"
      post "imports/:kind/preview",  to: "imports#preview"
      post "imports/:kind",          to: "imports#create"
      resource :email_settings, only: %i[show update destroy], controller: "email_settings" do
        post :test
      end

      # Where chat messages (Slack, Teams...) go
      resource :chat_settings, only: %i[show update destroy], controller: "chat_settings" do
        post :test
      end

      # Which AI provider is used (none until an administrator picks one)
      resource :ai_settings, only: %i[show update destroy], controller: "ai_settings" do
        post :test
      end

      # The signed-in user's own details (kredensial DIMATIKAN: via SSO pusat)
      resource :profile, only: %i[show update], controller: "profile"
      get "health",  to: "health#show"
      get "system_health", to: "system_health#show"
      get "data_usage", to: "data_usage#show"
      get "backups", to: "backups#index"
      # `format: false`: the name ends in .sql.gz, which Rails would otherwise take for a format.
      get "backups/:name/download", to: "backups#download", format: false, constraints: { name: %r{[^/]+} }

      resources :locations do
        collection { get :tree }
      end

      resources :assets do
        collection do
          get :lookup
          get :labels
        end
        member do
          get  :work_orders
          get  :sensor_readings
          get  :iot_rules
          get  :iot_alerts
          get  :history
          post :qr_code
        end
        resources :meters, only: %i[index create]
        resources :documents, only: %i[index create], controller: "asset_documents"
        resources :downtimes, only: %i[index create]
      end
      resources :downtimes, only: %i[update destroy] do
        post :restart, on: :member
      end
      resources :asset_documents, only: %i[destroy]

      # Meters (running hours, kilometres, cycles) and their readings
      resources :meters, only: %i[update destroy] do
        resources :readings, only: %i[index create], controller: "meter_readings"
      end

      get "schedule", to: "schedules#show"

      resources :work_orders do
        member do
          patch :assign
          patch :reschedule
          patch :approve
          patch :request_approval
          patch :start
          patch :complete
          patch :verify
          patch :reject
          patch :hold
          patch :cancel
          patch :transition
        end
        resources :comments,    only: %i[index create destroy]
        resources :attachments, only: %i[index create destroy]
        resources :parts, only: %i[index create destroy], controller: "work_order_parts"
        collection do
          get :overdue
          get :unassigned
        end
      end

      # Public, no account: report a problem (from an asset's QR label) and follow it with a link
      resources :work_requests, only: %i[create show], param: :token
      get "public_assets/:code", to: "work_requests#asset"
      get "public_request_form", to: "work_requests#form"

      resources :preventive_maintenances do
        collection { get :dashboard }
        member do
          patch :pause
          patch :resume
          patch :trigger
          get   :preview
        end
        resources :executions, only: %i[index], controller: "pm_executions" do
          member { patch :skip }
        end
      end

      # A report's filters kept under a name, and emailed weekly as a PDF
      resources :saved_reports, only: %i[index create update destroy] do
        member { post :send_now }
      end

      # Fields an administrator adds to work orders and parts
      resources :custom_fields, only: %i[index create update destroy] do
        collection { patch :reorder }
      end

      # Vendors and contractors, and the people to call at each
      resources :vendors do
        resources :contacts, only: %i[create update destroy], controller: "vendor_contacts"
      end

      resources :parts do
        member     { patch :adjust_stock }
        collection { get :low_stock }
      end

      # Asking for parts, approving, ordering and receiving them
      resources :purchase_orders, only: %i[index show create update] do
        member do
          post :approve
          post :reject
          post :order
          post :receive
          post :close
          post :cancel
        end
      end

      # ── IoT data ingestion (API key auth) ─────────────────────────────────
      post "iot/ingest",              to: "iot#ingest"

      # ── IoT data retrieval (JWT auth) ─────────────────────────────────────
      get "iot/assets/:id/readings",  to: "iot#readings",  as: :iot_asset_readings
      get "iot/assets/:id/latest",    to: "iot#latest",    as: :iot_asset_latest

      # ── IoT alerts ────────────────────────────────────────────────────────
      resources :iot_alerts, only: %i[index show] do
        collection do
          patch :bulk_acknowledge
          patch :bulk_resolve
        end
        member do
          patch :acknowledge
          patch :resolve
          patch :suppress
        end
      end

      # ── IoT rules management ──────────────────────────────────────────────
      resources :iot_rules do
        member do
          patch :pause
          patch :resume
          patch :archive
          post  :duplicate
          post  :test
        end
      end

      # ── API key management (admin only) ───────────────────────────────────
      resources :api_keys, only: %i[index create destroy]

      resources :users, only: %i[index show update destroy] do
        collection do
          get   :me
          post  :invite
          patch :bulk_role
          patch :bulk_deactivate
        end
        member do
          post  :resend_invitation
          patch :deactivate
          patch :reactivate
          patch :role
        end
      end

      # Public: look up and accept an invitation by its emailed token
      get  "invitations/:token",        to: "invitations#show",   as: :invitation
      post "invitations/:token/accept", to: "invitations#accept", as: :accept_invitation

      # ── Dashboard ─────────────────────────────────────────────────────────
      get "dashboard", to: "dashboard#index"

      # ── Reports ───────────────────────────────────────────────────────────
      namespace :reports do
        get "sites", to: "sites#show"
        get "work_orders/summary",                to: "work_orders#summary"
        get "work_orders/mttr",                   to: "work_orders#mttr"
        get "work_orders/backlog",                to: "work_orders#backlog"
        get "work_orders/technician_performance", to: "work_orders#technician_performance"

        get "costs/summary",                      to: "costs#summary"
        get "costs/by_asset",                     to: "costs#by_asset"
        get "costs/by_location",                  to: "costs#by_location"
        get "costs/by_vendor",                    to: "costs#by_vendor"

        get "assets/health",                      to: "assets#health"
        get "assets/cost_analysis",               to: "assets#cost_analysis"
        get "assets/downtime",                    to: "assets#downtime"
        get "assets/:id/history",                 to: "assets#history", as: :asset_history

        get "pm/compliance",                      to: "pm#compliance"
        get "pm/schedule_forecast",               to: "pm#schedule_forecast"

        get "iot/dashboard",                      to: "iot#dashboard"
        get "iot/alerts",                         to: "iot#alerts"
        get "iot/rule_effectiveness",             to: "iot#rule_effectiveness"
        get "iot/alert_summary",                  to: "iot#alert_summary"
        get "iot/sensor_trends",                  to: "iot#sensor_trends"
      end

      # ── Plugins (see Plugins and docs/plugins.md) ─────────────────────────
      plugin_name = /[a-z][a-z0-9_]{1,39}/ # as Plugins::KEY_FORMAT
      resources :plugins, only: %i[index update], param: :key, constraints: { key: plugin_name } do
        member do
          put    "channels/:channel_key", to: "plugins#update_channel",  constraints: { channel_key: plugin_name }
          delete "channels/:channel_key", to: "plugins#destroy_channel", constraints: { channel_key: plugin_name }
          post   "channels/:channel_key/test", to: "plugins#test_channel",    constraints: { channel_key: plugin_name }
        end
      end
      get "plugin_reports", to: "plugin_reports#index"
      get "plugin_reports/:plugin/:report", to: "plugin_reports#show",
          constraints: { plugin: plugin_name, report: plugin_name }

      # ── AI ────────────────────────────────────────────────────────────────
      namespace :ai do
        get "config", to: "config#show"
        post "assist", to: "assist#create"
        post "priority", to: "priority#create"
        post "work_order_draft", to: "drafts#create"
        get "forecasts/limits", to: "forecasts#limits"
        get "forecasts/parts", to: "forecasts#parts"
      end

      # Several sites in one install: a site is a top-level location of type site (see SiteAccess)
      resources :sites, only: %i[index create update] do
        member { put :people }
        put :enabled, on: :collection
      end

      # Sensor readings flagged as unusual without any limit being set (see Iot::AnomalyDetector)
      resources :sensor_anomalies, only: %i[index] do
        member do
          patch :acknowledge
          patch :dismiss
        end
      end

      # ── Activity logs ─────────────────────────────────────────────────────
      resources :activity_logs, only: [:index]
    end
  end
end
