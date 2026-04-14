Rails.application.routes.draw do
  resources :races do
    resources :stints, shallow: true
    resources :drivers, shallow: true
    resources :driver_availabilities, path: "availability", shallow: true do
      collection do
        post :toggle_slot
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "races#index"
end
