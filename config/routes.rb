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
    get "dashboard/plan" => "plans#show", as: :plan
    get "dashboard/account" => "accounts#show", as: :account
    patch "dashboard/account" => "accounts#update"
    put "dashboard/account" => "accounts#update"

    root "home#show"
  end

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end
