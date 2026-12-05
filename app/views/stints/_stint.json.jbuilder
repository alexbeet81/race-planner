json.extract! stint, :id, :number, :driver_id, :race_id, :start_at, :end_at, :ingame_start_at, :ingame_end_at, :calculated_laps, :actual_laps, :ideal_in_lap, :actual_in_lap, :created_at, :updated_at
json.url race_stint_url(stint.race, stint, format: :json)
