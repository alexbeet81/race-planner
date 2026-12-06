# What the team chooses for each Stint. The Schedule calculates the rest; the old planned-time columns go in a
# later migration, once nothing reads them.
class AddStintInputs < ActiveRecord::Migration[8.1]
  def change
    change_table :stints, bulk: true do |t|
      t.string :fuel_mode, null: false, default: "standard"
      t.boolean :change_tyres, null: false, default: false
      t.decimal :pace_adjustment, precision: 6, scale: 3
      t.datetime :actual_end_at
    end
  end
end
