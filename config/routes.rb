Rails.application.routes.draw do
  # Everything under a race is reached only through its Race Link token (ADR 0001): no shallow routes.
  resources :races do
    delete :forget, on: :member
    post :copy, on: :member
    get :share, on: :member
    resource :you, controller: "you", only: :update
    resource :edit_lock, path: "lock", only: %i[create update destroy]
    resources :stints, only: %i[index update] do
      collection do
        patch :unassign_all
        patch :reassign
      end
    end
    resources :drivers, only: %i[index show create update destroy] do
      resource :reference_laps, path: "lap-times", only: :update
    end
    resources :time_of_day_periods, path: "periods", only: %i[create update destroy]
    resources :driver_availabilities, path: "availability", only: :index do
      collection do
        post :paint
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check

  root "races#index"
end
