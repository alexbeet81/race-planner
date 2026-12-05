json.extract! driver_availability, :id, :status, :driver_id, :race_id, :window_start_at, :window_end_at, :created_at, :updated_at
json.url race_driver_availability_url(driver_availability.race, driver_availability, format: :json)
