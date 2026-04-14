class CreateRaces < ActiveRecord::Migration[8.0]
  def change
    create_table :races do |t|
      t.string :name
      t.interval :race_duration
      t.datetime :session_start
      t.datetime :ingame_start
      t.interval :green_flag_offset
      t.decimal :fuel_tank
      t.interval :average_lap_time

      t.timestamps
    end
  end
end
