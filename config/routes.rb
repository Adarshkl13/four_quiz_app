Rails.application.routes.draw do
  get "payments/pricing"
  get "payments/create"
  get "payments/callback"

  devise_for :users, controllers: {
    registrations: 'users/registrations',
    omniauth_callbacks: 'users/omniauth_callbacks',
    sessions: 'users/sessions'
  }


  root "home#index"

  resources :questions, only: [] do
    collection do
      get  :papers
      post :start_paper_quiz
      match :start_daily_quiz, via: [:get, :post]
      get  :take_quiz
      post :check_answer
      post :end_quiz
      get  :quiz_results
    end
  end


  resources :analytics, only: [] do
    collection { get :latest_attempt_analytics }
  end

  resources :pdfs, only: [:new, :create, :index]

  get '/analytics', to: redirect('/analytics/latest_attempt_analytics')

  # Payments
  get  '/payments/pricing',  to: 'payments#pricing',  as: :pricing_payments
  post '/payments/create',   to: 'payments#create',   as: :create_payment
  get  '/payments/callback', to: 'payments#callback', as: :callback_payment

  # Static
  get "/about",            to: "home#about",            as: :about
  get "/privacy_policy",   to: "home#privacy_policy",   as: :privacy_policy
  get "/terms_of_service", to: "home#terms_of_service", as: :terms_of_service

  # Contact
  resources :contacts, only: [:new, :create]
  get "/contact", to: "contacts#new", as: :contact
  get "/about_cetzone", to: "home#about_cetzone", as: :about_cetzone
  get "/privacy_policy_cetzone", to: "home#privacy_policy_cetzone", as: :privacy_policy_cetzone
  get "/terms_of_service_cetzone", to: "home#terms_of_service_cetzone", as: :terms_of_service_cetzone


  # Rails/PWA health
  get "up"              => "rails/health#show", as: :rails_health_check
  get "service-worker"  => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest"        => "rails/pwa#manifest",        as: :pwa_manifest
end