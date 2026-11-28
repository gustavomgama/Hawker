Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  root "home#index"

  resources :stops, only: %i[create update]
  resources :positions, only: :create
  resource :hawker, only: %i[show update]
end
