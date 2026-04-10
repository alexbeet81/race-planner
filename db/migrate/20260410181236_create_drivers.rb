class CreateDrivers < ActiveRecord::Migration[8.0]
  def change
    create_table :drivers do |t|
      t.string :name
      t.references :race, null: false, foreign_key: true

      t.timestamps
    end
  end
end
