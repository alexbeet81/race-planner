# One-way: the Schedule calculates planned times, laps and In-Laps, so the scaffold's stored copies go. Rolling
# back recreates the columns empty; what they held is gone.
class RemovePlannedStintColumns < ActiveRecord::Migration[8.1]
  def change
    change_table :stints, bulk: true do |t|
      t.remove :start_at, :end_at, :ingame_start_at, :ingame_end_at, type: :datetime
      t.remove :calculated_laps, :ideal_in_lap, type: :integer
    end
  end
end
