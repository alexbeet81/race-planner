class CreateDriverAvailabilities < ActiveRecord::Migration[8.0]
  def change
    create_table :driver_availabilities do |t|
      t.integer :status
      t.references :driver, null: false, foreign_key: true
      t.references :race, null: false, foreign_key: true
      t.datetime :window_start_at
      t.datetime :window_end_at

      t.timestamps
    end
  end
end
