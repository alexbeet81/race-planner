# Stints keep only inputs and actuals; planned times, laps and In-Laps are calculated by Schedule.
class StintPlanInputs < ActiveRecord::Migration[8.1]
  def change
    change_table :stints, bulk: true do |t|
      t.remove :start_at, :end_at, :ingame_start_at, :ingame_end_at, type: :datetime
      t.remove :calculated_laps, :ideal_in_lap, type: :integer
      t.string :fuel_mode, null: false, default: "standard"
      t.boolean :change_tyres, null: false, default: false
      t.decimal :pace_adjustment, precision: 6, scale: 3
      t.datetime :actual_end_at
      t.change_null :number, false
      t.index %i[race_id number], unique: true
    end
  end
end
