class CreateStints < ActiveRecord::Migration[8.0]
  def change
    create_table :stints do |t|
      t.integer :number
      t.references :driver, null: false, foreign_key: true
      t.references :race, null: false, foreign_key: true
      t.datetime :start_at
      t.datetime :end_at
      t.datetime :ingame_start_at
      t.datetime :ingame_end_at
      t.integer :calculated_laps
      t.integer :actual_laps
      t.integer :ideal_in_lap
      t.integer :actual_in_lap

      t.timestamps
    end
  end
end
