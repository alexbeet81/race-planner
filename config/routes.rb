Rails.application.routes.draw do
  # Everything under a race is reached only through its Share Link token (ADR 0001): no shallow routes.
  resources :races do
    delete :forget, on: :member
    post :copy, on: :member
    get :share, on: :member
    resource :chosen_driver, controller: "chosen_driver", only: :update
    resource :unlock, only: :create
    resource :password, controller: "race_passwords", only: %i[create update]
    resource :edit_lock, path: "lock", only: %i[create update destroy]
    resources :stints, only: %i[index show update] do
      collection do
        patch :unassign_all
        patch :reassign
      end
    end
    resources :drivers, only: %i[index show create update destroy] do
      resource :reference_laps, path: "lap-times", only: :update
    end
    resources :time_of_day_periods, path: "periods", only: %i[create update destroy]
    resources :driver_availabilities, path: "availability", only: %i[index create]
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "races#index"
end
