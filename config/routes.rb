Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  constraints Tenancy::HostConstraint.new(:apex) do
    get "login" => "sessions#new", as: :login
    post "login" => "sessions#create"
    delete "logout" => "sessions#destroy", as: :logout

    get "signup" => "registrations#new", as: :signup
    post "signup" => "registrations#create"

    get "password" => "passwords#new", as: :new_password
    post "password" => "passwords#create", as: :password
    get "password/:token/edit" => "passwords#edit", as: :edit_password
    patch "password/:token" => "passwords#update", as: :update_password
    put "password/:token" => "passwords#update"

    get "dashboard" => "dashboards#show", as: :dashboard
    get "dashboard/organization" => "organizations#show", as: :organization
    post "dashboard/organization" => "organizations#create"
    post "dashboard/organization/cancel" => "organizations#cancel", as: :cancel_organization
    get "dashboard/plan" => "plans#show", as: :plan
    get "dashboard/account" => "accounts#show", as: :account
    patch "dashboard/account" => "accounts#update"
    put "dashboard/account" => "accounts#update"

    root "home#show"
  end

  constraints Tenancy::HostConstraint.new(:admin) do
    get "login" => "staff_sessions#new", as: :staff_login
    post "login" => "staff_sessions#create"
    delete "logout" => "staff_sessions#destroy", as: :staff_logout

    get "groups" => "staff_groups#index", as: :staff_groups
    post "groups" => "staff_groups#create"
    get "groups/:id/edit" => "staff_groups#edit", as: :edit_staff_group, constraints: { id: /\d+/ }
    get "groups/:id" => "staff_groups#show", as: :staff_group, constraints: { id: /\d+/ }
    patch "groups/:id" => "staff_groups#update", constraints: { id: /\d+/ }
    put "groups/:id" => "staff_groups#update", constraints: { id: /\d+/ }
    delete "groups/:id" => "staff_groups#destroy", constraints: { id: /\d+/ }
    post "groups/:group_id/roles" => "staff_group_roles#create", as: :staff_group_roles
    delete "groups/:group_id/roles/:id" => "staff_group_roles#destroy", as: :staff_group_role
    post "groups/:group_id/memberships" => "staff_memberships#create", as: :staff_group_memberships
    delete "groups/:group_id/memberships/:id" => "staff_memberships#destroy", as: :staff_group_membership

    get "users" => "staff_users#index", as: :staff_users
    post "users" => "staff_users#create"
    get "users/:id/edit" => "staff_users#edit", as: :edit_staff_user, constraints: { id: /\d+/ }
    get "users/:id" => "staff_users#show", as: :staff_user, constraints: { id: /\d+/ }
    patch "users/:id" => "staff_users#update", constraints: { id: /\d+/ }
    put "users/:id" => "staff_users#update", constraints: { id: /\d+/ }
    delete "users/:id" => "staff_users#destroy", constraints: { id: /\d+/ }

    get "roles" => "staff_roles#index", as: :staff_roles
    post "roles" => "staff_roles#create"
    get "roles/:id/edit" => "staff_roles#edit", as: :edit_staff_role, constraints: { id: /\d+/ }
    get "roles/:id" => "staff_roles#show", as: :staff_role, constraints: { id: /\d+/ }
    patch "roles/:id" => "staff_roles#update", constraints: { id: /\d+/ }
    put "roles/:id" => "staff_roles#update", constraints: { id: /\d+/ }
    delete "roles/:id" => "staff_roles#destroy", constraints: { id: /\d+/ }

    get "organizations" => "staff_organizations#index", as: :staff_organizations
    get "organizations/:slug" => "staff_organizations#show", as: :staff_organization,
        constraints: { slug: /[a-z0-9]{3,32}/ }
    get "account" => "staff_accounts#show", as: :staff_account
    patch "account" => "staff_accounts#update"
    put "account" => "staff_accounts#update"

    root "staff_homes#show", as: :staff_root
  end

  constraints Tenancy::HostConstraint.new(:tenant) do
    get "login" => "tenant_sessions#new", as: :tenant_login
    post "login" => "tenant_sessions#create"
    delete "logout" => "tenant_sessions#destroy", as: :tenant_logout

    get "password" => "tenant_passwords#new", as: :new_tenant_password
    post "password" => "tenant_passwords#create", as: :tenant_password
    get "password/:token/edit" => "tenant_passwords#edit", as: :edit_tenant_password
    patch "password/:token" => "tenant_passwords#update", as: :update_tenant_password
    put "password/:token" => "tenant_passwords#update"

    get "account" => "tenant_accounts#show", as: :tenant_account
    patch "account" => "tenant_accounts#update"
    put "account" => "tenant_accounts#update"

    get "access/groups" => "tenant_groups#index", as: :tenant_groups
    post "access/groups" => "tenant_groups#create"
    get "access/groups/:id/edit" => "tenant_groups#edit", as: :edit_tenant_group, constraints: { id: /\d+/ }
    get "access/groups/:id" => "tenant_groups#show", as: :tenant_group, constraints: { id: /\d+/ }
    patch "access/groups/:id" => "tenant_groups#update", constraints: { id: /\d+/ }
    put "access/groups/:id" => "tenant_groups#update", constraints: { id: /\d+/ }
    delete "access/groups/:id" => "tenant_groups#destroy", constraints: { id: /\d+/ }
    post "access/groups/:group_id/roles" => "tenant_group_roles#create", as: :tenant_group_roles
    delete "access/groups/:group_id/roles/:id" => "tenant_group_roles#destroy", as: :tenant_group_role
    post "access/groups/:group_id/memberships" => "tenant_memberships#create", as: :tenant_group_memberships
    delete "access/groups/:group_id/memberships/:id" => "tenant_memberships#destroy", as: :tenant_group_membership

    get "access/roles" => "tenant_roles#index", as: :tenant_roles
    post "access/roles" => "tenant_roles#create"
    get "access/roles/:id/edit" => "tenant_roles#edit", as: :edit_tenant_role, constraints: { id: /\d+/ }
    get "access/roles/:id" => "tenant_roles#show", as: :tenant_role, constraints: { id: /\d+/ }
    patch "access/roles/:id" => "tenant_roles#update", constraints: { id: /\d+/ }
    put "access/roles/:id" => "tenant_roles#update", constraints: { id: /\d+/ }
    delete "access/roles/:id" => "tenant_roles#destroy", constraints: { id: /\d+/ }

    get "projects" => "tenant_projects#index", as: :tenant_projects
    post "projects" => "tenant_projects#create"
    get "projects/:id/edit" => "tenant_projects#edit", as: :edit_tenant_project,
        constraints: { id: /\d+/ }
    patch "projects/:id" => "tenant_projects#update", constraints: { id: /\d+/ }
    put "projects/:id" => "tenant_projects#update", constraints: { id: /\d+/ }
    delete "projects/:id" => "tenant_projects#destroy", constraints: { id: /\d+/ }
    get "projects/:id" => "tenant_projects#show", as: :tenant_project_show,
        constraints: { id: /\d+/ }

    get ":project_identifier" => "tenant_project_homes#show", as: :tenant_project,
        constraints: { project_identifier: /[a-z0-9]{12}/ }

    root "tenant_homes#show", as: :tenant_root
  end

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end
