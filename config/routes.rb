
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
end
