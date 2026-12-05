class CreateReferenceLaps < ActiveRecord::Migration[8.1]
  def change
    create_table :reference_laps do |t|
      t.references :driver, null: false, foreign_key: true
      t.references :time_of_day_period, null: false, foreign_key: true
      t.string :fuel_mode, null: false
      t.decimal :lap_time, precision: 7, scale: 3, null: false # seconds
      t.timestamps
    end
    add_index :reference_laps, %i[driver_id time_of_day_period_id fuel_mode], unique: true, name: "index_reference_laps_one_per_cell"
  end
end
