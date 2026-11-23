Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  constraints Tenancy::HostConstraint.new(:apex) do
    # Component catalog; the gem is in the development group only.
    mount Lookbook::Engine, at: "/lookbook" if Rails.env.development?

    get "login" => "portal/sessions#new", as: :login
    post "login" => "portal/sessions#create"
    delete "logout" => "portal/sessions#destroy", as: :logout
    resource :session_email_code, path: "login/code", controller: "portal/session_email_codes", only: %i[ new create show update ]

    get "signup" => "portal/registrations#new", as: :signup
    post "signup" => "portal/registrations#create"
    resource :registration_email_code, path: "signup/code", controller: "portal/registration_email_codes", only: %i[ show create update ]

    get "password" => "portal/passwords#new", as: :new_password
    post "password" => "portal/passwords#create", as: :password
    get "password/:token/edit" => "portal/passwords#edit", as: :edit_password
    patch "password/:token" => "portal/passwords#update", as: :update_password
    put "password/:token" => "portal/passwords#update"

    post "handoff/start/:slug" => "portal/handoffs#create", as: :start_portal_handoff, format: false
    get "handoff/issue" => "portal/handoffs#show", as: :portal_handoff, format: false

    get "dashboard" => "portal/dashboards#show", as: :dashboard
    get "dashboard/organization" => "portal/organizations#show", as: :organization
    post "dashboard/organization" => "portal/organizations#create"
    post "dashboard/organization/cancel" => "portal/organizations#cancel", as: :cancel_organization
    get "dashboard/plan" => "portal/plans#show", as: :plan
    get "dashboard/account" => "portal/accounts#show", as: :account
    patch "dashboard/account" => "portal/accounts#update"
    put "dashboard/account" => "portal/accounts#update"
    post "dashboard/account/email_code" => "portal/account_email_codes#create", as: :account_email_code
    patch "dashboard/account/email_code" => "portal/account_email_codes#update"
    delete "dashboard/account/sessions/:id" => "portal/account_sessions#destroy", as: :account_session, constraints: { id: /\d+/ }, format: false
    delete "dashboard/account/other_sessions" => "portal/account_other_sessions#destroy", as: :account_other_sessions
    get "dashboard/account/reauthentication/new" => "portal/reauthentications#new", as: :new_account_reauthentication
    post "dashboard/account/reauthentication" => "portal/reauthentications#create", as: :account_reauthentication
    post "dashboard/account/reauthentication/code" => "portal/reauthentication_codes#create", as: :account_reauthentication_code

    # Google sign-in: the request phase (POST /auth/google_oauth2) lives in the OmniAuth middleware, which
    # answers only that path and the callback, so the tenant's entry page under /auth/ reaches the app;
    # without credentials these routes do not exist (404), as on admin.* and the tenants.
    constraints ->(_request) { Authentication::ExternalProvider.configured? } do
      get "auth/:provider/callback" => "identity_sessions#create", as: :identity_session,
          constraints: { provider: /google_oauth2/ }
      get "auth/failure" => "identity_failures#show", as: :identity_failure
      get "auth/:provider/entry" => "identity_entries#show", as: :identity_entry,
          constraints: { provider: /google_oauth2/ }, format: false
      delete "dashboard/account/identities/:id" => "portal/account_identities#destroy", as: :account_identity,
             constraints: { id: /\d+/ }, format: false
    end

    get "docs(/:section)" => "docs#show", as: :docs, format: false,
        constraints: { section: /token|authentication|envelope|pagination|errors|rate-limit|records-(?:list|show|create|update|delete)/ }

    # Theme and language of the public frame: the account when signed in, host-only cookies otherwise.
    patch "preferences" => "preferences#update", as: :preferences, format: false

    root "home#show"
  end

  constraints Tenancy::HostConstraint.new(:admin) do
    get "login" => "staff/sessions#new", as: :staff_login
    post "login" => "staff/sessions#create"
    delete "logout" => "staff/sessions#destroy", as: :staff_logout

    get "organizations" => "staff/organizations#index", as: :staff_organizations
    get "organizations/:id" => "staff/organizations#show", as: :staff_organization,
        constraints: { id: /\d+/ }

    get "users" => "staff/users#index", as: :staff_users
    post "users" => "staff/users#create"
    get "users/group_choices" => "staff/users#group_choices", as: :staff_user_group_choices
    get "users/access_preview" => "staff/users#access_preview", as: :staff_user_access_preview
    get "users/:id/edit" => "staff/users#edit", as: :edit_staff_user, constraints: { id: /\d+/ }
    get "users/:id" => "staff/users#show", as: :staff_user, constraints: { id: /\d+/ }
    patch "users/:id" => "staff/users#update", constraints: { id: /\d+/ }
    put "users/:id" => "staff/users#update", constraints: { id: /\d+/ }
    delete "users/:id" => "staff/users#destroy", constraints: { id: /\d+/ }

    get "groups" => "staff/groups#index", as: :staff_groups
    post "groups" => "staff/groups#create"
    get "groups/:id/edit" => "staff/groups#edit", as: :edit_staff_group, constraints: { id: /\d+/ }
    get "groups/:id/member_choices" => "staff/groups#member_choices", as: :staff_group_member_choices,
        constraints: { id: /\d+/ }
    get "groups/:id/role_choices" => "staff/groups#role_choices", as: :staff_group_role_choices,
        constraints: { id: /\d+/ }
    get "groups/:id" => "staff/groups#show", as: :staff_group, constraints: { id: /\d+/ }
    patch "groups/:id" => "staff/groups#update", constraints: { id: /\d+/ }
    put "groups/:id" => "staff/groups#update", constraints: { id: /\d+/ }
    delete "groups/:id" => "staff/groups#destroy", constraints: { id: /\d+/ }

    get "roles" => "staff/roles#index", as: :staff_roles
    post "roles" => "staff/roles#create"
    get "roles/:id/edit" => "staff/roles#edit", as: :edit_staff_role, constraints: { id: /\d+/ }
    post "roles/:id/summary" => "staff/roles#summary", as: :staff_role_summary, constraints: { id: /\d+/ }
    get "roles/:id" => "staff/roles#show", as: :staff_role, constraints: { id: /\d+/ }
    patch "roles/:id" => "staff/roles#update", constraints: { id: /\d+/ }
    put "roles/:id" => "staff/roles#update", constraints: { id: /\d+/ }
    delete "roles/:id" => "staff/roles#destroy", constraints: { id: /\d+/ }

    get "emails" => "staff/emails#index", as: :staff_emails
    get "emails/:id" => "staff/emails#show", as: :staff_email, constraints: { id: /\d+/ }

    get "audit" => "staff/audit_events#index", as: :staff_audit_events
    get "audit/:id" => "staff/audit_events#show", as: :staff_audit_event, constraints: { id: /\d+/ }

    get "account" => "staff/accounts#show", as: :staff_account
    patch "account" => "staff/accounts#update"
    put "account" => "staff/accounts#update"

    root "staff/homes#show", as: :staff_root
  end

  constraints ->(request) { Tenancy::HostConstraint.handoff_consumption?(request) } do
    get Tenancy::HostConstraint::HANDOFF_CONSUME_PATH => "tenant/handoffs#consume", as: :consume_tenant_handoff, format: false
  end

  constraints Tenancy::HostConstraint.new(:tenant) do
    get "handoff/new" => "tenant/handoffs#new", as: :new_tenant_handoff, format: false
    scope path: "api", module: "api", as: :api, defaults: { format: :json } do
      post "tokens" => "tokens#create"
      get "account" => "accounts#show"
      patch "account" => "accounts#update"
      get "users" => "users#index"
      post "users" => "users#create"
      get "users/:id" => "users#show", constraints: { id: /\d+/ }
      patch "users/:id" => "users#update", constraints: { id: /\d+/ }
      delete "users/:id" => "users#destroy", constraints: { id: /\d+/ }

      get "projects" => "projects#index"
      post "projects" => "projects#create"
      get "projects/:identifier" => "projects#show", constraints: { identifier: /[a-z0-9]{12}/ }
      patch "projects/:identifier" => "projects#update", constraints: { identifier: /[a-z0-9]{12}/ }
      delete "projects/:identifier" => "projects#destroy", constraints: { identifier: /[a-z0-9]{12}/ }

      get "groups" => "groups#index"
      post "groups" => "groups#create"
      get "groups/:identifier" => "groups#show", constraints: { identifier: /[a-z0-9]+/ }
      patch "groups/:identifier" => "groups#update", constraints: { identifier: /[a-z0-9]+/ }
      delete "groups/:identifier" => "groups#destroy", constraints: { identifier: /[a-z0-9]+/ }

      get "roles" => "roles#index"
      post "roles" => "roles#create"
      get "roles/:identifier" => "roles#show", constraints: { identifier: /[a-z0-9]+/ }
      patch "roles/:identifier" => "roles#update", constraints: { identifier: /[a-z0-9]+/ }
      delete "roles/:identifier" => "roles#destroy", constraints: { identifier: /[a-z0-9]+/ }

      scope "projects/:project_identifier/:model_identifier",
            constraints: {
              project_identifier: /[a-z0-9]{12}/,
              model_identifier: /[a-z][a-z0-9_]{1,63}/
            } do
        get "/", to: "records#index"
        post "/", to: "records#create"
        get ":id", to: "records#show", constraints: { id: /\d+/ }
        patch ":id", to: "records#update", constraints: { id: /\d+/ }
        delete ":id", to: "records#destroy", constraints: { id: /\d+/ }
      end
    end

    get "login" => "tenant/sessions#new", as: :tenant_login
    post "login" => "tenant/sessions#create"
    post "login/google" => "tenant/google_sign_ins#create", as: :tenant_google_sign_in, format: false
    get "login/google/consume" => "tenant/google_sign_ins#show", as: :consume_tenant_google_sign_in, format: false
    delete "logout" => "tenant/sessions#destroy", as: :tenant_logout
    resource :tenant_session_email_code, path: "login/code", controller: "tenant/session_email_codes", only: %i[ new create show update ]
    get "signup" => "tenant/registrations#new", as: :tenant_signup
    post "signup" => "tenant/registrations#create"
    resource :tenant_registration_email_code, path: "signup/code", controller: "tenant/registration_email_codes", only: %i[ show create update ]
    post "signup/google" => "tenant/google_sign_ups#create", as: :tenant_google_sign_up, format: false
    get "signup/google/consume" => "tenant/google_sign_ups#show", as: :consume_tenant_google_sign_up, format: false

    get "password" => "tenant/passwords#new", as: :new_tenant_password
    post "password" => "tenant/passwords#create", as: :tenant_password
    get "password/:token/edit" => "tenant/passwords#edit", as: :edit_tenant_password
    patch "password/:token" => "tenant/passwords#update", as: :update_tenant_password
    put "password/:token" => "tenant/passwords#update"

    get "account" => "tenant/accounts#show", as: :tenant_account
    patch "account" => "tenant/accounts#update"
    put "account" => "tenant/accounts#update"
    post "account/email_code" => "tenant/account_email_codes#create", as: :tenant_account_email_code
    patch "account/email_code" => "tenant/account_email_codes#update"
    delete "account/sessions/:id" => "tenant/account_sessions#destroy", as: :tenant_account_session, constraints: { id: /\d+/ }, format: false
    delete "account/other_sessions" => "tenant/account_other_sessions#destroy", as: :tenant_account_other_sessions
    post "account/google" => "tenant/account_identities#create", as: :tenant_account_google, format: false
    get "account/google/consume" => "tenant/account_identities#show", as: :consume_tenant_account_google, format: false
    delete "account/identities/:id" => "tenant/account_identities#destroy", as: :tenant_account_identity,
           constraints: { id: /\d+/ }, format: false
    get "account/reauthentication/new" => "tenant/reauthentications#new", as: :new_tenant_account_reauthentication
    post "account/reauthentication" => "tenant/reauthentications#create", as: :tenant_account_reauthentication
    post "account/reauthentication/code" => "tenant/reauthentication_codes#create", as: :tenant_account_reauthentication_code

    get "settings" => "tenant/settings#show", as: :tenant_settings
    patch "settings" => "tenant/settings#update"
    put "settings" => "tenant/settings#update"

    get "projects" => "tenant/projects#index", as: :tenant_projects
    post "projects" => "tenant/projects#create"
    get "projects/:id/edit" => "tenant/projects#edit", as: :edit_tenant_project,
        constraints: { id: /\d+/ }
    patch "projects/:id" => "tenant/projects#update", constraints: { id: /\d+/ }
    put "projects/:id" => "tenant/projects#update", constraints: { id: /\d+/ }
    delete "projects/:id" => "tenant/projects#destroy", constraints: { id: /\d+/ }
    get "projects/:id" => "tenant/projects#show", as: :tenant_project_show,
        constraints: { id: /\d+/ }

    get "users" => "tenant/users#index", as: :tenant_users
    post "users" => "tenant/users#create"
    get "users/group_choices" => "tenant/users#group_choices", as: :tenant_user_group_choices
    get "users/access_preview" => "tenant/users#access_preview", as: :tenant_user_access_preview
    get "users/:id/edit" => "tenant/users#edit", as: :edit_tenant_user,
        constraints: { id: /\d+/ }
    patch "users/:id" => "tenant/users#update", constraints: { id: /\d+/ }
    put "users/:id" => "tenant/users#update", constraints: { id: /\d+/ }
    delete "users/:id" => "tenant/users#destroy", constraints: { id: /\d+/ }
    get "users/:id" => "tenant/users#show", as: :tenant_user,
        constraints: { id: /\d+/ }

    get "groups" => "tenant/groups#index", as: :tenant_groups
    post "groups" => "tenant/groups#create"
    get "groups/:id/edit" => "tenant/groups#edit", as: :edit_tenant_group,
        constraints: { id: /\d+/ }
    get "groups/:id/member_choices" => "tenant/groups#member_choices", as: :tenant_group_member_choices,
        constraints: { id: /\d+/ }
    get "groups/:id/role_choices" => "tenant/groups#role_choices", as: :tenant_group_role_choices,
        constraints: { id: /\d+/ }
    patch "groups/:id" => "tenant/groups#update", constraints: { id: /\d+/ }
    put "groups/:id" => "tenant/groups#update", constraints: { id: /\d+/ }
    delete "groups/:id" => "tenant/groups#destroy", constraints: { id: /\d+/ }
    get "groups/:id" => "tenant/groups#show", as: :tenant_group,
        constraints: { id: /\d+/ }

    get "roles" => "tenant/roles#index", as: :tenant_roles
    post "roles" => "tenant/roles#create"
    get "roles/:id/edit" => "tenant/roles#edit", as: :edit_tenant_role,
        constraints: { id: /\d+/ }
    post "roles/:id/summary" => "tenant/roles#summary", as: :tenant_role_summary, constraints: { id: /\d+/ }
    patch "roles/:id" => "tenant/roles#update", constraints: { id: /\d+/ }
    put "roles/:id" => "tenant/roles#update", constraints: { id: /\d+/ }
    delete "roles/:id" => "tenant/roles#destroy", constraints: { id: /\d+/ }
    get "roles/:id" => "tenant/roles#show", as: :tenant_role,
        constraints: { id: /\d+/ }

    get "emails" => "tenant/emails#index", as: :tenant_emails
    get "emails/:id" => "tenant/emails#show", as: :tenant_email, constraints: { id: /\d+/ }

    get "palette/records" => "tenant/palette_records#index", as: :tenant_palette_records

    get "audit" => "tenant/audit_events#index", as: :tenant_audit_events
    get "audit/:id" => "tenant/audit_events#show", as: :tenant_audit_event, constraints: { id: /\d+/ }

    scope ":project_identifier", constraints: { project_identifier: /[a-z0-9]{12}/ } do
      resources :models, controller: "tenant/models", as: :tenant_models, only: %i[ index show create update destroy ] do
        resources :attributes, controller: "tenant/models/attributes", only: %i[ create update destroy ]
        resource :attribute_order, controller: "tenant/models/attribute_orders", only: :update
        resources :unique_keys, controller: "tenant/models/unique_keys", only: %i[ create update destroy ]
        resource :publication, controller: "tenant/models/publications", only: :create
      end

      scope ":model_identifier", constraints: { model_identifier: /[a-z][a-z0-9_]{1,63}/ } do
        get "/", to: "tenant/records#index", as: :tenant_records
        post "/", to: "tenant/records#create"
        get "new", to: "tenant/records#new", as: :new_tenant_record
        get "relation_choices", to: "tenant/records#relation_choices", as: :tenant_record_relation_choices
        get "presence", to: "tenant/records#presence", as: :tenant_record_presence
        get "api(/:section)", to: "tenant/api_references#show", as: :tenant_api_reference, constraints: { section: /[a-z-]+/ }, format: false
        patch "bulk", to: "tenant/records#bulk_update", as: :bulk_tenant_records
        delete "bulk", to: "tenant/records#bulk_destroy"
        post "bulk/restore", to: "tenant/records#bulk_restore", as: :restore_bulk_tenant_records
        get ":id/edit", to: "tenant/records#edit", as: :edit_tenant_record, constraints: { id: /\d+/ }
        get ":id", to: "tenant/records#show", as: :tenant_record, constraints: { id: /\d+/ }
        patch ":id", to: "tenant/records#update", constraints: { id: /\d+/ }
        put ":id", to: "tenant/records#update", constraints: { id: /\d+/ }
        delete ":id", to: "tenant/records#destroy", constraints: { id: /\d+/ }
        post ":id/restore", to: "tenant/records#restore", as: :restore_tenant_record, constraints: { id: /\d+/ }
      end
    end

    get ":project_identifier" => "tenant/project_homes#show", as: :tenant_project,
        constraints: { project_identifier: /[a-z0-9]{12}/ }

    root "tenant/homes#show", as: :tenant_root
  end

  constraints Tenancy::MissingEnvironmentConstraint.new do
    get "(*path)" => "tenant/missing_environments#show"
  end

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end
