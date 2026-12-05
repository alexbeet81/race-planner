class RaceSettingsAndTimeOfDayPeriods < ActiveRecord::Migration[8.1]
  def change
    change_table :races, bulk: true do |t|
      # Green Flag is a real time now, not an offset; base lap time comes from Drivers' Reference Laps (#7).
      t.remove :green_flag_offset, type: :interval
      t.remove :ingame_start, type: :datetime
      t.remove :average_lap_time, type: :interval

      t.datetime :green_flag_at
      t.time :green_flag_time_of_day
      t.decimal :fuel_per_lap
      t.decimal :fuel_save_fuel_per_lap
      t.decimal :fuel_save_factor, null: false, default: 1.006
      t.interval :pit_stop_time
      t.interval :tyre_change_time
    end

    create_table :time_of_day_periods do |t|
      t.references :race, null: false, foreign_key: true
      t.string :name, null: false
      t.time :start_time_of_day, null: false
      t.decimal :factor, null: false
      t.timestamps
    end
    add_index :time_of_day_periods, [ :race_id, :start_time_of_day ], unique: true
  end
end
