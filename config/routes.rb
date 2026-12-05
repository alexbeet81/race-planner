Rails.application.routes.draw do
  # Everything under a race is reached only through its Race Link token (ADR 0001): no shallow routes.
  resources :races do
    delete :forget, on: :member
    resources :stints
    resources :drivers
    resources :driver_availabilities, path: "availability" do
      collection do
        post :toggle_slot
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "races#index"
end
