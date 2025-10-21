
Rails.application.routes.draw do
  devise_for :users
  root "home#index"

  resources :questions, only: [] do
    collection do
      # NEW
      get  :papers
      post :start_paper_quiz

      # existing
      post :start_daily_quiz
      get  :take_quiz
      post :check_answer
      get  :quiz_results
      post :end_quiz
    end
  end

  resources :analytics, only: [] do
    collection { get :latest_attempt_analytics }
  end
  resources :pdfs, only: [:new, :create, :index]

  get '/analytics', to: redirect('/analytics/latest_attempt_analytics')

  get "up" => "rails/health#show", as: :rails_health_check
  get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
  get "manifest"       => "rails/pwa#manifest",        as: :pwa_manifest


  get "/about",            to: "home#about",            as: :about
  get "/pricing",          to: "home#pricing",          as: :pricing
  get "/privacy_policy",   to: "home#privacy_policy",   as: :privacy_policy
  get "/terms_of_service", to: "home#terms_of_service", as: :terms_of_service
  resources :contacts, only: [:new, :create]
  get "/contact", to: "contacts#new", as: :contact
end
