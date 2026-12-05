json.extract! race, :name, :session_start, :green_flag_at, :green_flag_time_of_day, :fuel_tank, :fuel_per_lap,
              :fuel_save_fuel_per_lap, :fuel_save_factor, :created_at, :updated_at
json.race_duration race.race_duration&.to_i
json.pit_stop_time race.pit_stop_time&.to_i
json.tyre_change_time race.tyre_change_time&.to_i
json.time_of_day_periods race.time_of_day_periods, :name, :start_time_of_day, :factor
json.url race_url(race, format: :json)
