json.extract! driver, :id, :name, :race_id, :created_at, :updated_at
json.url race_driver_url(driver.race, driver, format: :json)
