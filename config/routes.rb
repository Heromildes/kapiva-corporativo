Rails.application.routes.draw do
  namespace :admin do
    resources :employees
    resources :cargos, only: [:index, :show, :create, :edit, :update, :destroy]
    resources :trails do
      collection do
        post :generate_api
      end
      member do
        post :create_step
        patch 'steps/:step_id', to: 'trails#update_step', as: :update_step
        delete 'steps/:step_id', to: 'trails#delete_step', as: :delete_step
        post 'steps/:step_id/modules', to: 'trails#create_module', as: :create_module
        patch 'steps/:step_id/modules/:module_id', to: 'trails#update_module', as: :update_module
        delete 'steps/:step_id/modules/:module_id', to: 'trails#delete_module', as: :delete_module
        post 'steps/:step_id/modules/:module_id/topics', to: 'trails#create_topic', as: :create_topic
        patch 'steps/:step_id/modules/:module_id/topics/:topic_id', to: 'trails#update_topic', as: :update_topic
        delete 'steps/:step_id/modules/:module_id/topics/:topic_id', to: 'trails#delete_topic', as: :delete_topic
        post 'toggle_topic', to: 'trails#toggle_topic', as: :toggle_topic
        post 'generate_summary', to: 'trails#generate_summary', as: :generate_summary
        get 'show_summary', to: 'trails#show_summary', as: :show_summary
        get 'show_audio_summary', to: 'trails#show_audio_summary', as: :show_audio_summary
        post 'generate_audio', to: 'trails#generate_audio', as: :generate_audio
        get 'check_audio_status', to: 'trails#check_audio_status', as: :check_audio_status
        post 'generate_point_explanation', to: 'trails#generate_point_explanation', as: :generate_point_explanation
        post 'generate_exercise', to: 'trails#generate_exercise', as: :generate_exercise
        get 'show_exercise', to: 'trails#show_exercise', as: :show_exercise
        get 'check_generation_status', to: 'trails#check_generation_status', as: :check_generation_status
        get 'trail_ranking', to: 'trails#trail_ranking', as: :trail_ranking
      end
    end
    resources :employee_groups do
      member do
        post :add_employee
        delete :remove_employee
      end
    end
  end
  
  namespace :employee do
    resources :trails, only: [:index, :show] do
      member do
        get 'show_summary', to: 'trails#show_summary', as: :show_summary
        get 'show_audio_summary', to: 'trails#show_audio_summary', as: :show_audio_summary
        post 'generate_audio', to: 'trails#generate_audio', as: :generate_audio
        get 'check_audio_status', to: 'trails#check_audio_status', as: :check_audio_status
        get 'show_exercise', to: 'trails#show_exercise', as: :show_exercise
        post 'generate_point_explanation', to: 'trails#generate_point_explanation', as: :generate_point_explanation
        post 'save_exercise_result', to: 'trails#save_exercise_result', as: :save_exercise_result
        post 'save_summary_result', to: 'trails#save_summary_result', as: :save_summary_result
        get 'trail_ranking', to: 'trails#trail_ranking', as: :trail_ranking
      end
    end
  end
  
  devise_for :users, controllers: {
    registrations: 'users/registrations'
  }
  
  # API routes
  namespace :api do
    namespace :v1 do
      post 'sessions', to: 'sessions#create'
      delete 'sessions', to: 'sessions#destroy'
      get 'sessions', to: 'sessions#show'
      resources :trails, only: [:index, :show] do
        member do
          get 'summary', to: 'trails#summary'
          get 'audio_summary', to: 'trails#audio_summary'
          get 'exercise', to: 'trails#exercise'
          post 'generate_point_explanation', to: 'trails#generate_point_explanation'
          post 'save_summary_result', to: 'trails#save_summary_result'
          post 'save_exercise_result', to: 'trails#save_exercise_result'
        end
      end
      get 'home', to: 'home#index'
      resources :rankings, only: [:index]
    end
  end
  
  get "home/index"
  get "rankings", to: "rankings#index", as: :rankings
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"

  root "home#index"
end
